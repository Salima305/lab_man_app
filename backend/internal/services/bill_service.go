package services

import (
	"context"
	"errors"
	"fmt"
	"math"
	"strings"
	"time"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/repositories"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
)

var (
	ErrInvalidBill          = errors.New("invalid bill details")
	ErrPatientNotFound      = errors.New("patient not found")
	ErrTestNotFound         = errors.New("selected test not found")
	ErrReportInitialization = errors.New("bill created but report initialization failed")
)

type BillService struct {
	billRepository    *repositories.BillRepository
	patientRepository *repositories.PatientRepository
	testRepository    *repositories.TestRepository
	reportService     *ReportService
}

func NewBillService(
	billRepository *repositories.BillRepository,
	patientRepository *repositories.PatientRepository,
	testRepository *repositories.TestRepository,
	reportService *ReportService,
) *BillService {
	return &BillService{
		billRepository:    billRepository,
		patientRepository: patientRepository,
		testRepository:    testRepository,
		reportService:     reportService,
	}
}

type CreateBillInput struct {
	PatientID   string
	TestIDs     []string
	Discount    float64
	PaymentMode models.PaymentMode
	CreatedBy   bson.ObjectID
}

func (s *BillService) CreateBill(
	ctx context.Context,
	input CreateBillInput,
) (*models.Bill, error) {
	input.PatientID = strings.TrimSpace(input.PatientID)

	if input.PatientID == "" ||
		len(input.TestIDs) == 0 ||
		input.Discount < 0 ||
		math.IsNaN(input.Discount) ||
		math.IsInf(input.Discount, 0) ||
		input.CreatedBy.IsZero() {
		return nil, ErrInvalidBill
	}

	switch input.PaymentMode {
	case models.PaymentCash, models.PaymentUPI, models.PaymentCard:
	default:
		return nil, ErrInvalidBill
	}

	patientObjectID, err := bson.ObjectIDFromHex(input.PatientID)
	if err != nil {
		return nil, ErrInvalidBill
	}

	patient, err := s.patientRepository.FindByID(ctx, patientObjectID)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, ErrPatientNotFound
	}
	if err != nil {
		return nil, err
	}

	billTests := make([]models.BillTest, 0, len(input.TestIDs))
	seenTests := make(map[bson.ObjectID]bool)
	var subtotal float64

	for _, testID := range input.TestIDs {
		testID = strings.TrimSpace(testID)

		objectID, err := bson.ObjectIDFromHex(testID)
		if err != nil || seenTests[objectID] {
			return nil, ErrInvalidBill
		}
		seenTests[objectID] = true

		test, err := s.testRepository.FindActiveByID(ctx, objectID)
		if errors.Is(err, mongo.ErrNoDocuments) {
			return nil, ErrTestNotFound
		}
		if err != nil {
			return nil, err
		}

		billTests = append(billTests, models.BillTest{
			TestID: objectID,
			Code:   test.Code,
			Name:   test.Name,
			Price:  test.Price,
		})

		subtotal += test.Price
	}

	subtotal = math.Round(subtotal*100) / 100

	if input.Discount > subtotal {
		return nil, ErrInvalidBill
	}

	total := math.Round((subtotal-input.Discount)*100) / 100

	id := bson.NewObjectID()

	bill := &models.Bill{
		ID:           id,
		BillID:       "BILL-" + id.Hex(),
		PatientID:    patient.ID,
		PatientName:  patient.Name,
		PatientPhone: patient.Phone,
		Tests:        billTests,
		Subtotal:     subtotal,
		Discount:     input.Discount,
		TotalAmount:  total,
		PaymentMode:  input.PaymentMode,
		CreatedBy:    input.CreatedBy,
		CreatedAt:    time.Now(),
	}

	// Save the bill first.
	if err := s.billRepository.Create(ctx, bill); err != nil {
		return nil, err
	}

	// Automatically initialize one report for each billed test.
	_, err = s.reportService.InitializeReportsForBill(ctx, bill.ID)
	if err != nil {
		// The bill already exists. Return it so the handler
		// can tell the client not to create the bill again.
		return bill, fmt.Errorf(
			"%w: %v",
			ErrReportInitialization,
			err,
		)
	}

	return bill, nil
}

func (s *BillService) GetBills(
	ctx context.Context,
	page int64,
	limit int64,
) ([]models.Bill, int64, error) {
	return s.billRepository.ListPaginated(ctx, page, limit)
}
