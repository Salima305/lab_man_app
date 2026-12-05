package services

import (
	"context"
	"errors"
	"math"
	"strings"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/repositories"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
)

var (
	ErrTestCodeExists      = errors.New("test code already exists")
	ErrInvalidTest         = errors.New("invalid test details")
	ErrCatalogTestNotFound = errors.New("catalog test not found")
)

type TestService struct {
	testRepository *repositories.TestRepository
}

func NewTestService(testRepository *repositories.TestRepository) *TestService {
	return &TestService{testRepository: testRepository}
}

func (s *TestService) CreateTest(ctx context.Context, test *models.Test) error {
	if err := normalizeAndValidateTest(test); err != nil {
		return err
	}
	err := s.testRepository.Create(ctx, test)
	if mongo.IsDuplicateKeyError(err) {
		return ErrTestCodeExists
	}
	return err
}

func (s *TestService) UpdateTest(ctx context.Context, id bson.ObjectID, test *models.Test) error {
	if err := normalizeAndValidateTest(test); err != nil {
		return err
	}
	matched, err := s.testRepository.Update(ctx, id, test)
	if err != nil {
		if mongo.IsDuplicateKeyError(err) {
			return ErrTestCodeExists
		}
		return err
	}
	if !matched {
		return ErrCatalogTestNotFound
	}
	return nil
}

func (s *TestService) DeleteTest(ctx context.Context, id bson.ObjectID) error {
	matched, err := s.testRepository.Deactivate(ctx, id)
	if err != nil {
		return err
	}
	if !matched {
		return ErrCatalogTestNotFound
	}
	return nil
}

func (s *TestService) GetTests(ctx context.Context) ([]models.Test, error) {
	return s.testRepository.List(ctx)
}

func normalizeAndValidateTest(test *models.Test) error {
	test.Code = strings.ToUpper(strings.TrimSpace(test.Code))
	test.Name = strings.TrimSpace(test.Name)
	test.Category = strings.TrimSpace(test.Category)
	if test.Code == "" || test.Name == "" || test.Category == "" {
		return ErrInvalidTest
	}
	if math.IsNaN(test.Price) || math.IsInf(test.Price, 0) || test.Price < 0 {
		return ErrInvalidTest
	}
	for i := range test.Parameters {
		parameter := &test.Parameters[i]
		parameter.Name = strings.TrimSpace(parameter.Name)
		parameter.Unit = strings.TrimSpace(parameter.Unit)
		if parameter.Name == "" || parameter.Unit == "" ||
			math.IsNaN(parameter.MinNormal) || math.IsInf(parameter.MinNormal, 0) ||
			math.IsNaN(parameter.MaxNormal) || math.IsInf(parameter.MaxNormal, 0) ||
			parameter.MinNormal > parameter.MaxNormal {
			return ErrInvalidTest
		}
	}
	return nil
}
