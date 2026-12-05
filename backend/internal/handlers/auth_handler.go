package handlers

import (
	"errors"
	"log"
	"net/http"
	"strings"

	"lab-man-app/backend/internal/services"
	"lab-man-app/backend/internal/validators"

	"github.com/gin-gonic/gin"
)

type AuthHandler struct {
	authService *services.AuthService
}

func NewAuthHandler(authService *services.AuthService) *AuthHandler {
	return &AuthHandler{
		authService: authService,
	}
}

// Request structures

type LoginRequest struct {
	Email    string `json:"email"`
	Password string `json:"password"`
}

type CreateStaffRequest struct {
	Name  string `json:"name"`
	Email string `json:"email"`
}

type ActivateStaffRequest struct {
	Token    string `json:"token"`
	Password string `json:"password"`
}

type ForgotPasswordRequest struct {
	Email string `json:"email"`
}

type ResetPasswordRequest struct {
	Email       string `json:"email"`
	OTP         string `json:"otp"`
	NewPassword string `json:"newPassword"`
}

type RefreshRequest struct {
	RefreshToken string `json:"refreshToken"`
}
type GoogleLoginRequest struct {
	IDToken string `json:"idToken"`
}

// Login

func (h *AuthHandler) Login(c *gin.Context) {
	var request LoginRequest

	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Invalid request body",
		})
		return
	}

	request.Email = strings.ToLower(strings.TrimSpace(request.Email))

	validationErrors := validators.ValidateLoginInput(
		request.Email,
		request.Password,
	)

	if len(validationErrors) > 0 {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Validation failed",
			"errors":  validationErrors,
		})
		return
	}

	response, err := h.authService.Login(
		c.Request.Context(),
		request.Email,
		request.Password,
	)

	if err != nil {
		if errors.Is(err, services.ErrInvalidCredentials) {
			c.JSON(http.StatusUnauthorized, gin.H{
				"status":  "error",
				"message": "Invalid email or password",
			})
			return
		}

		c.JSON(http.StatusInternalServerError, gin.H{
			"status":  "error",
			"message": "An internal server error occurred",
		})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"status":  "success",
		"message": "Login successful",
		"data":    response,
	})
}

// Admin creates a Staff invitation

func (h *AuthHandler) Refresh(c *gin.Context) {
	var request RefreshRequest
	if err := c.ShouldBindJSON(&request); err != nil || strings.TrimSpace(request.RefreshToken) == "" {
		c.JSON(http.StatusBadRequest, gin.H{"status": "error", "message": "Refresh token is required"})
		return
	}
	response, err := h.authService.Refresh(c.Request.Context(), request.RefreshToken)
	if err != nil {
		if errors.Is(err, services.ErrInvalidCredentials) {
			c.JSON(http.StatusUnauthorized, gin.H{"status": "error", "message": "Invalid or expired refresh token"})
			return
		}
		log.Printf("token refresh failed: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{"status": "error", "message": "Unable to refresh session"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"status": "success", "data": response})
}
func (h *AuthHandler) Logout(c *gin.Context) {
	var request RefreshRequest
	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"status": "error", "message": "Invalid request body"})
		return
	}
	if err := h.authService.Logout(c.Request.Context(), request.RefreshToken); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"status": "error", "message": "Unable to end session"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"status": "success", "message": "Logged out successfully"})
}

func (h *AuthHandler) CreateStaff(c *gin.Context) {
	var request CreateStaffRequest

	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Invalid request body",
		})
		return
	}

	request.Name = strings.TrimSpace(request.Name)
	request.Email = strings.ToLower(strings.TrimSpace(request.Email))

	if request.Name == "" {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Name is required",
		})
		return
	}

	validationErrors := validators.ValidateEmail(request.Email)

	if len(validationErrors) > 0 {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Validation failed",
			"errors":  validationErrors,
		})
		return
	}

	err := h.authService.CreateStaffInvitation(
		c.Request.Context(),
		request.Name,
		request.Email,
	)

	if err != nil {
		if errors.Is(err, services.ErrEmailAlreadyExists) {
			c.JSON(http.StatusConflict, gin.H{
				"status":  "error",
				"message": "Email is already registered",
			})
			return
		}

		c.JSON(http.StatusInternalServerError, gin.H{
			"status":  "error",
			"message": "Failed to create Staff invitation",
		})
		return
	}

	c.JSON(http.StatusCreated, gin.H{
		"status":  "success",
		"message": "Staff invitation sent successfully",
	})
}

// Staff activates an account using an invitation

func (h *AuthHandler) ActivateStaff(c *gin.Context) {
	var request ActivateStaffRequest

	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Invalid request body",
		})
		return
	}

	tokenErrors := validators.ValidateInvitationToken(request.Token)
	passwordErrors := validators.ValidateNewPassword(request.Password)

	for key, message := range passwordErrors {
		tokenErrors[key] = message
	}

	if len(tokenErrors) > 0 {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Validation failed",
			"errors":  tokenErrors,
		})
		return
	}

	err := h.authService.ActivateStaff(
		c.Request.Context(),
		request.Token,
		request.Password,
	)

	if err != nil {
		if activationErrorStatus(err) == http.StatusBadRequest {
			c.JSON(http.StatusBadRequest, gin.H{
				"status":  "error",
				"message": "Invalid or expired invitation",
			})
			return
		}

		// Service and database failures are server errors, not bad invitations.
		log.Printf("Staff activation failed: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{
			"status":  "error",
			"message": "Unable to activate Staff account",
		})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"status":  "success",
		"message": "Staff account activated successfully",
	})
}

// Forgot Password

func (h *AuthHandler) ForgotPassword(c *gin.Context) {
	var request ForgotPasswordRequest

	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Invalid request body",
		})
		return
	}

	request.Email = strings.ToLower(strings.TrimSpace(request.Email))

	validationErrors := validators.ValidateEmail(request.Email)

	if len(validationErrors) > 0 {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Validation failed",
			"errors":  validationErrors,
		})
		return
	}

	err := h.authService.RequestPasswordReset(
		c.Request.Context(),
		request.Email,
	)

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{
			"status":  "error",
			"message": "Unable to process password reset request",
		})
		return
	}

	// Generic response prevents account enumeration.
	c.JSON(http.StatusOK, gin.H{
		"status":  "success",
		"message": "If the account exists, a password reset code has been sent",
	})
}

// Reset Password

func (h *AuthHandler) ResetPassword(c *gin.Context) {
	var request ResetPasswordRequest

	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Invalid request body",
		})
		return
	}

	request.Email = strings.ToLower(strings.TrimSpace(request.Email))

	validationErrors := validators.ValidateEmail(request.Email)
	otpErrors := validators.ValidateOTP(request.OTP)
	passwordErrors := validators.ValidateNewPassword(request.NewPassword)

	for key, message := range otpErrors {
		validationErrors[key] = message
	}

	for key, message := range passwordErrors {
		validationErrors[key] = message
	}

	if len(validationErrors) > 0 {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Validation failed",
			"errors":  validationErrors,
		})
		return
	}

	err := h.authService.ResetPassword(
		c.Request.Context(),
		request.Email,
		request.OTP,
		request.NewPassword,
	)

	if err != nil {
		if errors.Is(err, services.ErrInvalidPasswordResetCode) {
			c.JSON(http.StatusBadRequest, gin.H{"status": "error", "message": "Invalid or expired password reset code"})
			return
		}
		log.Printf("password reset failed: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{"status": "error", "message": "Unable to reset password"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"status":  "success",
		"message": "Password reset successfully",
	})
}

// Google Sign-In

func (h *AuthHandler) GoogleLogin(c *gin.Context) {
	var request GoogleLoginRequest

	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Invalid request body",
		})
		return
	}

	validationErrors := validators.ValidateGoogleIDToken(
		request.IDToken,
	)

	if len(validationErrors) > 0 {
		c.JSON(http.StatusBadRequest, gin.H{
			"status":  "error",
			"message": "Validation failed",
			"errors":  validationErrors,
		})
		return
	}

	response, err := h.authService.GoogleLogin(
		c.Request.Context(),
		request.IDToken,
	)

	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{
			"status":  "error",
			"message": "Google sign-in failed",
		})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"status":  "success",
		"message": "Google sign-in successful",
		"data":    response,
	})
}

func activationErrorStatus(err error) int {
	if errors.Is(err, services.ErrInvalidInvitation) {
		return http.StatusBadRequest
	}

	return http.StatusInternalServerError
}
