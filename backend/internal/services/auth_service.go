package services

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"errors"
	"fmt"
	"math/big"
	"net/url"
	"strings"
	"time"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/repositories"
	"lab-man-app/backend/internal/utils"

	"github.com/golang-jwt/jwt/v5"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"golang.org/x/crypto/bcrypt"
)

var ErrInvalidCredentials = errors.New("invalid email or password")
var ErrEmailAlreadyExists = errors.New("email already exists")
var ErrInvalidInvitation = errors.New("invalid or expired invitation")
var ErrInvalidPasswordResetCode = errors.New("invalid or expired password reset code")

const (
	accessTokenDuration      = 15 * time.Minute
	refreshTokenDuration     = 30 * 24 * time.Hour
	invitationDuration       = 24 * time.Hour
	passwordResetDuration    = 5 * time.Minute
	maxPasswordResetAttempts = 5
)

type AuthService struct {
	userRepository    *repositories.UserRepository
	refreshRepository *repositories.RefreshSessionRepository
	jwtSecret         string

	mailer             *utils.Mailer
	googleClientID     string
	staffActivationURL string
}

type LoginResponse struct {
	AccessToken           string       `json:"accessToken"`
	RefreshToken          string       `json:"refreshToken"`
	AccessTokenExpiresAt  time.Time    `json:"accessTokenExpiresAt"`
	RefreshTokenExpiresAt time.Time    `json:"refreshTokenExpiresAt"`
	User                  UserResponse `json:"user"`
}

type UserResponse struct {
	ID    string          `json:"id"`
	Name  string          `json:"name"`
	Email string          `json:"email"`
	Role  models.UserRole `json:"role"`
}

type Claims struct {
	Role      models.UserRole `json:"role"`
	TokenType string          `json:"tokenType"`
	jwt.RegisteredClaims
}

func NewAuthService(
	userRepository *repositories.UserRepository,
	refreshRepository *repositories.RefreshSessionRepository,
	jwtSecret string,
) *AuthService {
	return &AuthService{
		userRepository:    userRepository,
		refreshRepository: refreshRepository,
		jwtSecret:         jwtSecret,
	}
}

// ConfigureAuthFeatures connects the additional authentication dependencies.
// main.go will call this after creating the AuthService.
func (s *AuthService) ConfigureAuthFeatures(
	mailer *utils.Mailer,
	googleClientID string,
	staffActivationURL string,
) {
	s.mailer = mailer
	s.googleClientID = strings.TrimSpace(googleClientID)
	s.staffActivationURL = strings.TrimRight(strings.TrimSpace(staffActivationURL), "/")
}

// Login supports existing email/password authentication.
func (s *AuthService) Login(
	ctx context.Context,
	email string,
	password string,
) (*LoginResponse, error) {
	email = strings.ToLower(strings.TrimSpace(email))

	user, err := s.userRepository.FindByEmail(ctx, email)
	if err != nil {
		if errors.Is(err, mongo.ErrNoDocuments) {
			return nil, ErrInvalidCredentials
		}

		return nil, fmt.Errorf("failed to find user: %w", err)
	}

	if err := bcrypt.CompareHashAndPassword(
		[]byte(user.PasswordHash),
		[]byte(password),
	); err != nil {
		return nil, ErrInvalidCredentials
	}

	if !user.IsActive {
		return nil, ErrInvalidCredentials
	}

	return s.createLoginResponse(ctx, user)
}

// CreateStaffInvitation creates a new inactive Staff account or resends
// an invitation to an existing inactive Staff account.
func (s *AuthService) CreateStaffInvitation(
	ctx context.Context,
	name string,
	email string,
) error {
	if s.mailer == nil {
		return errors.New("email service is not configured")
	}

	if s.staffActivationURL == "" {
		return errors.New("frontend activation URL is not configured")
	}

	name = strings.TrimSpace(name)
	email = strings.ToLower(strings.TrimSpace(email))

	if name == "" || email == "" {
		return errors.New("name and email are required")
	}

	user, err := s.userRepository.FindByEmail(ctx, email)

	if err == nil {
		if user.IsActive || user.Role != models.RoleStaff {
			return ErrEmailAlreadyExists
		}
	} else if !errors.Is(err, mongo.ErrNoDocuments) {
		return fmt.Errorf("failed to check existing user: %w", err)
	} else {
		user = &models.User{
			ID:        bson.NewObjectID(),
			Name:      name,
			Email:     email,
			Role:      models.RoleStaff,
			IsActive:  false,
			CreatedAt: time.Now(),
		}

		if err := s.userRepository.Create(ctx, user); err != nil {
			if mongo.IsDuplicateKeyError(err) {
				return ErrEmailAlreadyExists
			}

			return fmt.Errorf("failed to create Staff account: %w", err)
		}
	}

	rawToken, tokenHash, err := generateInvitationToken()
	if err != nil {
		return err
	}

	expiresAt := time.Now().Add(invitationDuration)

	if err := s.userRepository.SetInvitation(
		ctx,
		user.ID,
		tokenHash,
		expiresAt,
	); err != nil {
		return fmt.Errorf("failed to save invitation: %w", err)
	}

	activationURL := s.staffActivationURL + "/activate-staff?token=" +
		url.QueryEscape(rawToken)

	if err := s.mailer.SendStaffInvitation(
		email,
		name,
		activationURL,
	); err != nil {
		return fmt.Errorf("failed to send Staff invitation: %w", err)
	}

	return nil
}

// ActivateStaff verifies the invitation and sets the Staff password.
func (s *AuthService) ActivateStaff(
	ctx context.Context,
	rawToken string,
	password string,
) error {
	tokenHash := hashToken(strings.TrimSpace(rawToken))

	passwordHash, err := bcrypt.GenerateFromPassword(
		[]byte(password),
		bcrypt.DefaultCost,
	)
	if err != nil {
		return fmt.Errorf("failed to hash password: %w", err)
	}

	activated, err := s.userRepository.ActivateByInvitation(
		ctx,
		tokenHash,
		string(passwordHash),
		time.Now(),
	)
	if err != nil {
		return fmt.Errorf("failed to activate Staff account: %w", err)
	}

	if !activated {
		return ErrInvalidInvitation
	}

	return nil
}

// RequestPasswordReset sends an OTP if an active account exists.
// It returns nil for unknown or inactive accounts to avoid account enumeration.
func (s *AuthService) RequestPasswordReset(
	ctx context.Context,
	email string,
) error {
	if s.mailer == nil {
		return errors.New("email service is not configured")
	}

	email = strings.ToLower(strings.TrimSpace(email))

	user, err := s.userRepository.FindByEmail(ctx, email)
	if err != nil {
		if errors.Is(err, mongo.ErrNoDocuments) {
			return nil
		}

		return fmt.Errorf("failed to find user: %w", err)
	}

	if !user.IsActive {
		return nil
	}

	otp, err := generateOTP()
	if err != nil {
		return err
	}

	otpHash, err := bcrypt.GenerateFromPassword(
		[]byte(otp),
		bcrypt.DefaultCost,
	)
	if err != nil {
		return fmt.Errorf("failed to hash OTP: %w", err)
	}

	expiresAt := time.Now().Add(passwordResetDuration)

	saved, err := s.userRepository.SetPasswordResetOTP(
		ctx,
		email,
		string(otpHash),
		expiresAt,
	)
	if err != nil {
		return fmt.Errorf("failed to save password reset OTP: %w", err)
	}

	if !saved {
		return nil
	}

	if err := s.mailer.SendPasswordResetOTP(
		email,
		user.Name,
		otp,
	); err != nil {
		return fmt.Errorf("failed to send password reset email: %w", err)
	}

	return nil
}

// ResetPassword verifies the OTP and updates the password.
func (s *AuthService) ResetPassword(
	ctx context.Context,
	email string,
	otp string,
	newPassword string,
) error {
	email = strings.ToLower(strings.TrimSpace(email))

	user, err := s.userRepository.FindByEmail(ctx, email)
	if err != nil {
		if errors.Is(err, mongo.ErrNoDocuments) {
			return ErrInvalidPasswordResetCode
		}
		return fmt.Errorf("failed to find account for password reset: %w", err)
	}

	if !user.IsActive ||
		user.PasswordResetOTPHash == "" ||
		user.PasswordResetOTPExpiresAt == nil ||
		time.Now().After(*user.PasswordResetOTPExpiresAt) ||
		user.PasswordResetOTPAttempts >= maxPasswordResetAttempts {
		return ErrInvalidPasswordResetCode
	}

	if err := bcrypt.CompareHashAndPassword(
		[]byte(user.PasswordResetOTPHash),
		[]byte(otp),
	); err != nil {
		if incrementErr := s.userRepository.IncrementPasswordResetAttempts(
			ctx,
			email,
		); incrementErr != nil {
			return fmt.Errorf("failed to update OTP attempts: %w", incrementErr)
		}

		return ErrInvalidPasswordResetCode
	}

	newPasswordHash, err := bcrypt.GenerateFromPassword(
		[]byte(newPassword),
		bcrypt.DefaultCost,
	)
	if err != nil {
		return fmt.Errorf("failed to hash new password: %w", err)
	}

	reset, err := s.userRepository.ResetPasswordByOTP(
		ctx,
		email,
		user.PasswordResetOTPHash,
		string(newPasswordHash),
		time.Now(),
	)
	if err != nil {
		return fmt.Errorf("failed to reset password: %w", err)
	}

	if !reset {
		return ErrInvalidPasswordResetCode
	}
	if err := s.refreshRepository.RevokeAll(ctx, user.ID); err != nil {
		return fmt.Errorf("password updated but could not revoke sessions: %w", err)
	}
	return nil
}

// GoogleLogin verifies the Google ID token and signs in an existing LabFlow user.
// It does not create new LabFlow accounts.
func (s *AuthService) GoogleLogin(
	ctx context.Context,
	idToken string,
) (*LoginResponse, error) {
	googleUser, err := utils.VerifyGoogleIDToken(
		ctx,
		idToken,
		s.googleClientID,
	)
	if err != nil {
		return nil, ErrInvalidCredentials
	}

	user, err := s.userRepository.FindByGoogleSub(
		ctx,
		googleUser.GoogleSub,
	)

	if err == nil {
		if !user.IsActive {
			return nil, ErrInvalidCredentials
		}

		return s.createLoginResponse(ctx, user)
	}

	if !errors.Is(err, mongo.ErrNoDocuments) {
		return nil, fmt.Errorf("failed to find Google account: %w", err)
	}

	user, err = s.userRepository.FindByEmail(
		ctx,
		googleUser.Email,
	)
	if err != nil {
		return nil, ErrInvalidCredentials
	}

	if !user.IsActive {
		return nil, ErrInvalidCredentials
	}

	if user.GoogleSub != "" && user.GoogleSub != googleUser.GoogleSub {
		return nil, ErrInvalidCredentials
	}

	if user.GoogleSub == "" {
		if err := s.userRepository.LinkGoogleSub(
			ctx,
			user.ID,
			googleUser.GoogleSub,
		); err != nil {
			return nil, fmt.Errorf("failed to link Google account: %w", err)
		}
	}

	return s.createLoginResponse(ctx, user)
}

func (s *AuthService) createLoginResponse(
	ctx context.Context,
	user *models.User,
) (*LoginResponse, error) {
	now := time.Now().UTC()
	accessExpiresAt := now.Add(accessTokenDuration)
	refreshExpiresAt := now.Add(refreshTokenDuration)
	accessToken, err := s.generateAccessToken(user, now, accessExpiresAt)
	if err != nil {
		return nil, err
	}
	refreshToken, err := s.createRefreshToken(ctx, user.ID, now, refreshExpiresAt)
	if err != nil {
		return nil, err
	}
	return &LoginResponse{
		AccessToken: accessToken, RefreshToken: refreshToken,
		AccessTokenExpiresAt: accessExpiresAt, RefreshTokenExpiresAt: refreshExpiresAt,
		User: UserResponse{
			ID:    user.ID.Hex(),
			Name:  user.Name,
			Email: user.Email,
			Role:  user.Role,
		},
	}, nil
}

func (s *AuthService) generateAccessToken(user *models.User, now, expires time.Time) (string, error) {
	claims := Claims{Role: user.Role, TokenType: "access", RegisteredClaims: jwt.RegisteredClaims{Subject: user.ID.Hex(), IssuedAt: jwt.NewNumericDate(now), ExpiresAt: jwt.NewNumericDate(expires)}}
	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	value, err := token.SignedString([]byte(s.jwtSecret))
	if err != nil {
		return "", fmt.Errorf("failed to generate access token: %w", err)
	}
	return value, nil
}
func (s *AuthService) createRefreshToken(ctx context.Context, userID bson.ObjectID, now, expires time.Time) (string, error) {
	raw, err := generateOpaqueToken()
	if err != nil {
		return "", err
	}
	session := &models.RefreshSession{ID: bson.NewObjectID(), UserID: userID, TokenHash: hashToken(raw), ExpiresAt: expires, CreatedAt: now}
	if err = s.refreshRepository.Create(ctx, session); err != nil {
		return "", fmt.Errorf("failed to save refresh session: %w", err)
	}
	return raw, nil
}
func generateOpaqueToken() (string, error) {
	b := make([]byte, 32)
	if _, err := rand.Read(b); err != nil {
		return "", fmt.Errorf("failed to generate refresh token: %w", err)
	}
	return base64.RawURLEncoding.EncodeToString(b), nil
}
func (s *AuthService) Refresh(ctx context.Context, raw string) (*LoginResponse, error) {
	raw = strings.TrimSpace(raw)
	if raw == "" {
		return nil, ErrInvalidCredentials
	}
	now := time.Now().UTC()
	session, err := s.refreshRepository.FindValid(ctx, hashToken(raw), now)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, ErrInvalidCredentials
	}
	if err != nil {
		return nil, fmt.Errorf("failed to find refresh session: %w", err)
	}
	user, err := s.userRepository.FindByID(ctx, session.UserID)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, ErrInvalidCredentials
	}
	if err != nil {
		return nil, fmt.Errorf("failed to find refresh session user: %w", err)
	}
	accessExpires := now.Add(accessTokenDuration)
	refreshExpires := now.Add(refreshTokenDuration)
	access, err := s.generateAccessToken(user, now, accessExpires)
	if err != nil {
		return nil, err
	}
	next, err := generateOpaqueToken()
	if err != nil {
		return nil, err
	}
	nextSession := &models.RefreshSession{ID: bson.NewObjectID(), UserID: user.ID, TokenHash: hashToken(next), ExpiresAt: refreshExpires, CreatedAt: now}
	rotated, err := s.refreshRepository.Rotate(ctx, hashToken(raw), nextSession, now)
	if err != nil {
		return nil, fmt.Errorf("failed to rotate refresh token: %w", err)
	}
	if !rotated {
		return nil, ErrInvalidCredentials
	}
	return &LoginResponse{AccessToken: access, RefreshToken: next, AccessTokenExpiresAt: accessExpires, RefreshTokenExpiresAt: refreshExpires, User: UserResponse{ID: user.ID.Hex(), Name: user.Name, Email: user.Email, Role: user.Role}}, nil
}
func (s *AuthService) Logout(ctx context.Context, raw string) error {
	if strings.TrimSpace(raw) == "" {
		return nil
	}
	return s.refreshRepository.Revoke(ctx, hashToken(strings.TrimSpace(raw)))
}

func generateInvitationToken() (string, string, error) {
	bytes := make([]byte, 32)

	if _, err := rand.Read(bytes); err != nil {
		return "", "", fmt.Errorf("failed to generate invitation token: %w", err)
	}

	rawToken := base64.RawURLEncoding.EncodeToString(bytes)

	return rawToken, hashToken(rawToken), nil
}

func hashToken(token string) string {
	hash := sha256.Sum256([]byte(token))
	return hex.EncodeToString(hash[:])
}

func generateOTP() (string, error) {
	number, err := rand.Int(rand.Reader, big.NewInt(1000000))
	if err != nil {
		return "", fmt.Errorf("failed to generate OTP: %w", err)
	}

	return fmt.Sprintf("%06d", number.Int64()), nil
}
