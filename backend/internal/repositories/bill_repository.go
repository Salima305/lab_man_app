package repositories

import (
	"context"

	"lab-man-app/backend/internal/models"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type BillRepository struct {
	collection *mongo.Collection
}

func NewBillRepository(db *mongo.Database) *BillRepository {
	return &BillRepository{
		collection: db.Collection("bills"),
	}
}

func (r *BillRepository) EnsureIndexes(ctx context.Context) error {
	_, err := r.collection.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys:    bson.D{{Key: "billId", Value: 1}},
		Options: options.Index().SetUnique(true),
	})
	if err != nil {
		return err
	}

	_, err = r.collection.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys: bson.D{{Key: "patientId", Value: 1}},
	})
	if err != nil {
		return err
	}

	return nil
}

func (r *BillRepository) Create(
	ctx context.Context,
	bill *models.Bill,
) error {
	_, err := r.collection.InsertOne(ctx, bill)
	return err
}

func (r *BillRepository) FindByID(
	ctx context.Context,
	id bson.ObjectID,
) (*models.Bill, error) {
	var bill models.Bill

	err := r.collection.FindOne(
		ctx,
		bson.D{{Key: "_id", Value: id}},
	).Decode(&bill)

	if err != nil {
		return nil, err
	}

	return &bill, nil
}

func (r *BillRepository) List(
	ctx context.Context,
) ([]models.Bill, error) {
	cursor, err := r.collection.Find(
		ctx,
		bson.D{},
		options.Find().SetSort(
			bson.D{{Key: "createdAt", Value: -1}},
		),
	)
	if err != nil {
		return nil, err
	}
	defer cursor.Close(ctx)

	var bills []models.Bill

	if err := cursor.All(ctx, &bills); err != nil {
		return nil, err
	}

	return bills, nil
}

func (r *BillRepository) ListPaginated(
	ctx context.Context,
	page int64,
	limit int64,
) ([]models.Bill, int64, error) {
	filter := bson.D{}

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

	bills := make([]models.Bill, 0)

	if err := cursor.All(ctx, &bills); err != nil {
		return nil, 0, err
	}

	return bills, total, nil
}
