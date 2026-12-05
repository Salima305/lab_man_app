package services

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"time"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/repositories"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
)

var (
	ErrDownloadReportNotFound = errors.New("report not found")
	ErrReportNotCompleted     = errors.New("only completed reports can be downloaded")
	ErrInvalidDownloadToken   = errors.New("invalid or expired download link")
)

const reportDownloadValidity = 24 * time.Hour

type ReportDownloadService struct {
	reportRepository   *repositories.ReportRepository
	downloadRepository *repositories.ReportDownloadRepository
}

func NewReportDownloadService(
	reportRepository *repositories.ReportRepository,
	downloadRepository *repositories.ReportDownloadRepository,
) *ReportDownloadService {
	return &ReportDownloadService{
		reportRepository:   reportRepository,
		downloadRepository: downloadRepository,
	}
}

// CreateDownloadToken creates a time-limited link for a completed report.
// The returned token is shown only once; MongoDB stores its hash.
func (s *ReportDownloadService) CreateDownloadToken(
	ctx context.Context,
	reportID bson.ObjectID,
) (string, time.Time, error) {
	report, err := s.reportRepository.FindByID(ctx, reportID)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return "", time.Time{}, ErrDownloadReportNotFound
	}
	if err != nil {
		return "", time.Time{}, err
	}

	if report.Status != models.ReportCompleted {
		return "", time.Time{}, ErrReportNotCompleted
	}

	tokenBytes := make([]byte, 32)
	if _, err := rand.Read(tokenBytes); err != nil {
		return "", time.Time{}, err
	}

	token := hex.EncodeToString(tokenBytes)
	tokenHash := sha256.Sum256([]byte(token))

	now := time.Now().UTC()
	expiresAt := now.Add(reportDownloadValidity)

	download := &models.ReportDownload{
		ID:        bson.NewObjectID(),
		ReportID:  reportID,
		TokenHash: hex.EncodeToString(tokenHash[:]),
		ExpiresAt: expiresAt,
		CreatedAt: now,
	}

	if err := s.downloadRepository.Create(ctx, download); err != nil {
		return "", time.Time{}, err
	}

	return token, expiresAt, nil
}

// GetReportByToken validates a download token and retrieves its report.
func (s *ReportDownloadService) GetReportByToken(
	ctx context.Context,
	token string,
) (*models.Report, error) {
	if len(token) != 64 {
		return nil, ErrInvalidDownloadToken
	}

	if _, err := hex.DecodeString(token); err != nil {
		return nil, ErrInvalidDownloadToken
	}

	tokenHash := sha256.Sum256([]byte(token))

	download, err := s.downloadRepository.FindValidByTokenHash(
		ctx,
		hex.EncodeToString(tokenHash[:]),
		time.Now().UTC(),
	)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, ErrInvalidDownloadToken
	}
	if err != nil {
		return nil, err
	}

	report, err := s.reportRepository.FindByID(ctx, download.ReportID)
	if errors.Is(err, mongo.ErrNoDocuments) {
		return nil, ErrDownloadReportNotFound
	}
	if err != nil {
		return nil, err
	}

	if report.Status != models.ReportCompleted {
		return nil, ErrReportNotCompleted
	}

	return report, nil
}
