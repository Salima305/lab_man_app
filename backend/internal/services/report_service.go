package services

import (
	"context"
	"errors"
	"strings"
	"time"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/repositories"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
)

var (
	ErrInvalidReport  = errors.New("invalid report details")
	ErrBillNotFound   = errors.New("bill not found")
	ErrReportNotFound = errors.New("report not found")
	ErrReportExists   = errors.New("reports already initialized for this bill")
)

type ReportService struct {
	reportRepository  *repositories.ReportRepository
	billRepository    *repositories.BillRepository
	testRepository    *repositories.TestRepository
	patientRepository *repositories.PatientRepository
}

func NewReportService(
	reportRepository *repositories.ReportRepository,
	billRepository *repositories.BillRepository,
	testRepository *repositories.TestRepository,
	patientRepository *repositories.PatientRepository,
) *ReportService {
	return &ReportService{
		reportRepository:  reportRepository,
		billRepository:    billRepository,
		testRepository:    testRepository,
		patientRepository: patientRepository,
	}
}

type ReportParameterInput struct {
	Name  string
	Value float64
}

type UpdateReportInput struct {
	Parameters []ReportParameterInput
	Remarks    string
	Status     models.ReportStatus
}

// Creates one pending report for every test in a bill.
func (s *ReportService) InitializeReportsForBill(
	ctx context.Context,
	billID bson.ObjectID,
) ([]models.Report, error) {
	bill, err := s.billRepository.FindByID(ctx, billID)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, ErrBillNotFound
	}
	if err != nil {
		return nil, err
	}

	existing, err := s.reportRepository.FindByBillID(ctx, billID)
	if err != nil {
		return nil, err
	}

	patient, patientErr := s.patientRepository.FindByID(ctx, bill.PatientID)
	if patientErr != nil {
		return nil, patientErr
	}

	// Track test IDs that already have reports.
	existingTestIDs := make(map[bson.ObjectID]bool)

	for _, report := range existing {
		existingTestIDs[report.TestID] = true
	}

	// Return existing reports along with any newly created reports.
	reports := make([]models.Report, 0, len(bill.Tests))
	reports = append(reports, existing...)

	for _, billedTest := range bill.Tests {
		// Skip reports that have already been created.
		if existingTestIDs[billedTest.TestID] {
			continue
		}

		test, err := s.testRepository.FindByID(ctx, billedTest.TestID)
		if errors.Is(err, mongo.ErrNoDocuments) {
			return nil, ErrTestNotFound
		}
		if err != nil {
			return nil, err
		}

		parameters := make([]models.ReportParameter, 0, len(test.Parameters))

		for _, parameter := range test.Parameters {
			parameters = append(parameters, models.ReportParameter{
				Name:      parameter.Name,
				Value:     nil,
				Unit:      parameter.Unit,
				MinNormal: parameter.MinNormal,
				MaxNormal: parameter.MaxNormal,
				Flag:      "",
			})
		}

		now := time.Now()

		report := models.Report{
			ID:            bson.NewObjectID(),
			BillID:        bill.ID,
			PatientID:     bill.PatientID,
			TestID:        billedTest.TestID,
			BillNumber:    bill.BillID,
			PatientName:   bill.PatientName,
			PatientNumber: patient.PatientID, PatientAge: patient.Age, PatientGender: patient.Gender, PatientPhone: patient.Phone,
			TestName: billedTest.Name, TestCode: billedTest.Code, TestCategory: test.Category,
			Parameters: parameters,
			Status:     models.ReportPending,
			CreatedBy:  bill.CreatedBy,
			CreatedAt:  now,
			UpdatedAt:  now,
		}

		if err := s.reportRepository.Create(ctx, &report); err != nil {
			return nil, err
		}

		reports = append(reports, report)
		existingTestIDs[billedTest.TestID] = true
	}

	return reports, nil
}

// Saves report results as a draft or completes the report.
func (s *ReportService) UpdateReport(
	ctx context.Context,
	reportID bson.ObjectID,
	input UpdateReportInput,
) (*models.Report, error) {
	report, err := s.reportRepository.FindByID(ctx, reportID)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, ErrReportNotFound
	}
	if err != nil {
		return nil, err
	}

	if report.Status == models.ReportCompleted {
		return nil, ErrInvalidReport
	}

	if input.Status != models.ReportDraft &&
		input.Status != models.ReportCompleted {
		return nil, ErrInvalidReport
	}

	test, err := s.testRepository.FindByID(ctx, report.TestID)
	if err != nil {
		return nil, err
	}

	expected := make(map[string]models.TestParameter)

	for _, parameter := range test.Parameters {
		expected[parameter.Name] = parameter
	}

	// Start with previously saved values so omitted draft fields
	// do not erase results that were entered earlier.
	values := make(map[string]float64)

	for _, parameter := range report.Parameters {
		if parameter.Value == nil {
			continue
		}

		if _, exists := expected[parameter.Name]; !exists {
			continue
		}

		values[parameter.Name] = *parameter.Value
	}

	// New values from the request replace previously saved values.
	provided := make(map[string]float64)

	for _, inputParameter := range input.Parameters {
		name := strings.TrimSpace(inputParameter.Name)

		if _, exists := expected[name]; !exists {
			return nil, ErrInvalidReport
		}

		if _, exists := provided[name]; exists {
			return nil, ErrInvalidReport
		}

		provided[name] = inputParameter.Value
		values[name] = inputParameter.Value
	}

	// A completed report must have a value for every expected parameter.
	// A value of zero is valid because the map stores the actual value.
	if input.Status == models.ReportCompleted {
		for _, parameter := range test.Parameters {
			if _, exists := values[parameter.Name]; !exists {
				return nil, ErrInvalidReport
			}
		}
	}

	// Rebuild parameters in the order defined by the laboratory test.
	updatedParameters := make(
		[]models.ReportParameter,
		0,
		len(test.Parameters),
	)

	for _, parameter := range test.Parameters {
		value, hasValue := values[parameter.Name]

		var valuePointer *float64
		flag := ""

		if hasValue {
			// Create a pointer so zero remains distinguishable
			// from an unentered result.
			valuePointer = &value

			if value < parameter.MinNormal {
				flag = "L"
			} else if value > parameter.MaxNormal {
				flag = "H"
			}
		}

		updatedParameters = append(updatedParameters, models.ReportParameter{
			Name:      parameter.Name,
			Value:     valuePointer,
			Unit:      parameter.Unit,
			MinNormal: parameter.MinNormal,
			MaxNormal: parameter.MaxNormal,
			Flag:      flag,
		})
	}

	now := time.Now()

	report.Parameters = updatedParameters
	report.Remarks = strings.TrimSpace(input.Remarks)
	report.Status = input.Status
	report.UpdatedAt = now

	if input.Status == models.ReportCompleted {
		report.CompletedAt = &now
	} else {
		report.CompletedAt = nil
	}

	if err := s.reportRepository.Update(ctx, reportID, report); err != nil {
		return nil, err
	}

	return report, nil
}

// GetReport retrieves one laboratory report.
func (s *ReportService) GetReport(
	ctx context.Context,
	reportID bson.ObjectID,
) (*models.Report, error) {
	return s.reportRepository.FindByID(ctx, reportID)
}

// GetReports retrieves paginated laboratory reports
// with optional search and status filters.
func (s *ReportService) GetReports(
	ctx context.Context,
	page int64,
	limit int64,
	search string,
	status string,
) ([]models.Report, int64, error) {
	return s.reportRepository.ListPaginated(
		ctx,
		page,
		limit,
		search,
		status,
	)
}
