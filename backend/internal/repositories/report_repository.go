package repositories

import (
	"context"
	"regexp"

	"lab-man-app/backend/internal/models"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type ReportRepository struct {
	collection *mongo.Collection
}

func NewReportRepository(db *mongo.Database) *ReportRepository {
	return &ReportRepository{
		collection: db.Collection("reports"),
	}
}

func (r *ReportRepository) EnsureIndexes(ctx context.Context) error {
	indexes := []mongo.IndexModel{
		{
			Keys: bson.D{
				{Key: "billId", Value: 1},
				{Key: "testId", Value: 1},
			},
			Options: options.Index().SetUnique(true),
		},
		{
			Keys: bson.D{{Key: "patientId", Value: 1}},
		},
		{
			Keys: bson.D{{Key: "status", Value: 1}},
		},
	}

	_, err := r.collection.Indexes().CreateMany(ctx, indexes)
	return err
}

func (r *ReportRepository) Create(
	ctx context.Context,
	report *models.Report,
) error {
	_, err := r.collection.InsertOne(ctx, report)
	return err
}

func (r *ReportRepository) FindByID(
	ctx context.Context,
	id bson.ObjectID,
) (*models.Report, error) {
	var report models.Report

	err := r.collection.FindOne(
		ctx,
		bson.D{{Key: "_id", Value: id}},
	).Decode(&report)

	if err != nil {
		return nil, err
	}

	return &report, nil
}

func (r *ReportRepository) FindByBillID(
	ctx context.Context,
	billID bson.ObjectID,
) ([]models.Report, error) {
	cursor, err := r.collection.Find(
		ctx,
		bson.D{{Key: "billId", Value: billID}},
		options.Find().SetSort(
			bson.D{{Key: "createdAt", Value: -1}},
		),
	)
	if err != nil {
		return nil, err
	}
	defer cursor.Close(ctx)

	reports := make([]models.Report, 0)

	if err := cursor.All(ctx, &reports); err != nil {
		return nil, err
	}

	return reports, nil
}

func (r *ReportRepository) Update(
	ctx context.Context,
	id bson.ObjectID,
	report *models.Report,
) error {
	_, err := r.collection.UpdateOne(
		ctx,
		bson.D{{Key: "_id", Value: id}},
		bson.D{{Key: "$set", Value: bson.D{
			{Key: "parameters", Value: report.Parameters},
			{Key: "remarks", Value: report.Remarks},
			{Key: "status", Value: report.Status},
			{Key: "updatedAt", Value: report.UpdatedAt},
			{Key: "completedAt", Value: report.CompletedAt},
		}}},
	)

	return err
}

func (r *ReportRepository) List(ctx context.Context) ([]models.Report, error) {
	cursor, err := r.collection.Find(ctx, bson.D{})
	if err != nil {
		return nil, err
	}
	defer cursor.Close(ctx)

	reports := make([]models.Report, 0)

	if err := cursor.All(ctx, &reports); err != nil {
		return nil, err
	}

	return reports, nil
}

func (r *ReportRepository) ListPaginated(
	ctx context.Context,
	page int64,
	limit int64,
	search string,
	status string,
) ([]models.Report, int64, error) {
	filter := bson.D{}

	if status != "" {
		filter = append(filter, bson.E{
			Key:   "status",
			Value: status,
		})
	}

	if search != "" {
		searchPattern := bson.D{
			{Key: "$regex", Value: regexp.QuoteMeta(search)},
			{Key: "$options", Value: "i"},
		}

		searchConditions := bson.A{
			bson.D{{Key: "patientName", Value: searchPattern}},
			bson.D{{Key: "billNumber", Value: searchPattern}},
			bson.D{{Key: "testName", Value: searchPattern}},
		}

		// Also support exact searches using a MongoDB patient ObjectID.
		if patientID, err := bson.ObjectIDFromHex(search); err == nil {
			searchConditions = append(
				searchConditions,
				bson.D{{Key: "patientId", Value: patientID}},
			)
		}

		filter = append(filter, bson.E{
			Key:   "$or",
			Value: searchConditions,
		})
	}

	total, err := r.collection.CountDocuments(ctx, filter)
	if err != nil {
		return nil, 0, err
	}

	skip := (page - 1) * limit

	findOptions := options.Find().
		SetSort(bson.D{{Key: "createdAt", Value: -1}}).
		SetSkip(skip).
		SetLimit(limit)

	cursor, err := r.collection.Find(ctx, filter, findOptions)
	if err != nil {
		return nil, 0, err
	}
	defer cursor.Close(ctx)

	reports := make([]models.Report, 0)

	if err := cursor.All(ctx, &reports); err != nil {
		return nil, 0, err
	}

	return reports, total, nil
}
