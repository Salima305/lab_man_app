package services

import (
	"context"
	"errors"
	"strings"
	"unicode/utf8"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/repositories"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
)

var (
	ErrProfileNotFound = errors.New("profile not found")
	ErrInvalidName     = errors.New("profile name is invalid")
)

type ProfileService struct {
	userRepository *repositories.UserRepository
}

func NewProfileService(userRepository *repositories.UserRepository) *ProfileService {
	return &ProfileService{userRepository: userRepository}
}

func (s *ProfileService) GetProfile(
	ctx context.Context,
	userID string,
) (*models.UserProfile, error) {
	user, err := s.findActiveUser(ctx, userID)
	if err != nil {
		return nil, err
	}
	return profileFromUser(user), nil
}

func (s *ProfileService) UpdateName(
	ctx context.Context,
	userID string,
	name string,
) (*models.UserProfile, error) {
	name = strings.TrimSpace(name)
	if name == "" || utf8.RuneCountInString(name) > 100 {
		return nil, ErrInvalidName
	}

	id, err := bson.ObjectIDFromHex(userID)
	if err != nil {
		return nil, ErrProfileNotFound
	}
	if err := s.userRepository.UpdateName(ctx, id, name); err != nil {
		if errors.Is(err, mongo.ErrNoDocuments) {
			return nil, ErrProfileNotFound
		}
		return nil, err
	}
	return s.GetProfile(ctx, userID)
}

func (s *ProfileService) findActiveUser(
	ctx context.Context,
	userID string,
) (*models.User, error) {
	id, err := bson.ObjectIDFromHex(userID)
	if err != nil {
		return nil, ErrProfileNotFound
	}
	user, err := s.userRepository.FindByID(ctx, id)
	if err != nil {
		if errors.Is(err, mongo.ErrNoDocuments) {
			return nil, ErrProfileNotFound
		}
		return nil, err
	}
	return user, nil
}

func profileFromUser(user *models.User) *models.UserProfile {
	return &models.UserProfile{
		ID:        user.ID.Hex(),
		Name:      user.Name,
		Email:     user.Email,
		Role:      user.Role,
		CreatedAt: user.CreatedAt,
	}
}
