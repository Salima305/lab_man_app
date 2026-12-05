package repositories

import (
	"context"
	"time"

	"lab-man-app/backend/internal/models"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type ReportDownloadRepository struct {
	collection *mongo.Collection
}

func NewReportDownloadRepository(db *mongo.Database) *ReportDownloadRepository {
	return &ReportDownloadRepository{
		collection: db.Collection("report_downloads"),
	}
}

// EnsureIndexes creates indexes for secure token lookup and automatic expiry.
func (r *ReportDownloadRepository) EnsureIndexes(ctx context.Context) error {
	_, err := r.collection.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys:    bson.D{{Key: "tokenHash", Value: 1}},
		Options: options.Index().SetUnique(true),
	})
	if err != nil {
		return err
	}

	_, err = r.collection.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys:    bson.D{{Key: "expiresAt", Value: 1}},
		Options: options.Index().SetExpireAfterSeconds(0),
	})

	return err
}

func (r *ReportDownloadRepository) Create(
	ctx context.Context,
	download *models.ReportDownload,
) error {
	_, err := r.collection.InsertOne(ctx, download)
	return err
}

// FindValidByTokenHash returns a token only when it has not expired.
func (r *ReportDownloadRepository) FindValidByTokenHash(
	ctx context.Context,
	tokenHash string,
	now time.Time,
) (*models.ReportDownload, error) {
	var download models.ReportDownload

	err := r.collection.FindOne(
		ctx,
		bson.D{
			{Key: "tokenHash", Value: tokenHash},
			{Key: "expiresAt", Value: bson.D{
				{Key: "$gt", Value: now},
			}},
		},
	).Decode(&download)

	if err != nil {
		return nil, err
	}

	return &download, nil
}
