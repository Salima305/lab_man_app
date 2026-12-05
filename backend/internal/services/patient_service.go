package services

import (
	"context"
	"errors"
	"strings"
	"time"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/repositories"

	"go.mongodb.org/mongo-driver/v2/bson"
)

var ErrInvalidPatient = errors.New("invalid patient details")

type PatientService struct {
	repository *repositories.PatientRepository
}

func NewPatientService(repository *repositories.PatientRepository) *PatientService {
	return &PatientService{repository: repository}
}

type CreatePatientInput struct {
	Name   string
	Age    int
	Gender models.PatientGender
	Phone  string
}

func (s *PatientService) CreatePatient(
	ctx context.Context,
	input CreatePatientInput,
) (*models.Patient, error) {
	input.Name = strings.TrimSpace(input.Name)
	input.Phone = strings.TrimSpace(input.Phone)
	input.Gender = models.PatientGender(strings.ToLower(strings.TrimSpace(string(input.Gender))))

	if input.Name == "" || input.Age < 0 || input.Age > 130 || input.Phone == "" {
		return nil, ErrInvalidPatient
	}

	switch input.Gender {
	case models.GenderMale, models.GenderFemale, models.GenderOther:
	default:
		return nil, ErrInvalidPatient
	}

	id := bson.NewObjectID()

	patient := &models.Patient{
		ID:        id,
		PatientID: "PAT-" + id.Hex(),
		Name:      input.Name,
		Age:       input.Age,
		Gender:    input.Gender,
		Phone:     input.Phone,
		CreatedAt: time.Now(),
	}

	if err := s.repository.Create(ctx, patient); err != nil {
		return nil, err
	}

	return patient, nil
}

func (s *PatientService) SearchByPhone(
	ctx context.Context,
	phone string,
) ([]models.Patient, error) {
	phone = strings.TrimSpace(phone)

	if phone == "" {
		return nil, ErrInvalidPatient
	}

	return s.repository.FindByPhone(ctx, phone)
}

func (s *PatientService) SearchByPhonePaginated(
	ctx context.Context,
	phone string,
	page int64,
	limit int64,
) ([]models.Patient, int64, error) {
	phone = strings.TrimSpace(phone)

	if phone == "" {
		return nil, 0, ErrInvalidPatient
	}

	return s.repository.FindByPhonePaginated(
		ctx,
		phone,
		page,
		limit,
	)
}
