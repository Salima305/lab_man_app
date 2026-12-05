package repositories

import (
	"context"

	"lab-man-app/backend/internal/models"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type TestRepository struct {
	collection *mongo.Collection
}

func NewTestRepository(db *mongo.Database) *TestRepository {
	return &TestRepository{collection: db.Collection("tests")}
}

func (r *TestRepository) EnsureIndexes(ctx context.Context) error {
	_, err := r.collection.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys:    bson.D{{Key: "code", Value: 1}},
		Options: options.Index().SetUnique(true),
	})
	return err
}

func (r *TestRepository) Create(ctx context.Context, test *models.Test) error {
	_, err := r.collection.InsertOne(ctx, test)
	return err
}

func (r *TestRepository) Update(ctx context.Context, id bson.ObjectID, test *models.Test) (bool, error) {
	result, err := r.collection.UpdateOne(
		ctx,
		activeTestFilter(id),
		bson.D{{Key: "$set", Value: bson.D{
			{Key: "code", Value: test.Code},
			{Key: "name", Value: test.Name},
			{Key: "category", Value: test.Category},
			{Key: "price", Value: test.Price},
			{Key: "parameters", Value: test.Parameters},
		}}},
	)
	if err != nil {
		return false, err
	}
	return result.MatchedCount == 1, nil
}

// Deactivate hides a test from billing while retaining historical records.
func (r *TestRepository) Deactivate(ctx context.Context, id bson.ObjectID) (bool, error) {
	result, err := r.collection.UpdateOne(
		ctx,
		activeTestFilter(id),
		bson.D{{Key: "$set", Value: bson.D{{Key: "isActive", Value: false}}}},
	)
	if err != nil {
		return false, err
	}
	return result.MatchedCount == 1, nil
}

// FindByID includes inactive tests so reports can finish from historical bills.
func (r *TestRepository) FindByID(ctx context.Context, id bson.ObjectID) (*models.Test, error) {
	var test models.Test
	if err := r.collection.FindOne(ctx, bson.D{{Key: "_id", Value: id}}).Decode(&test); err != nil {
		return nil, err
	}
	return &test, nil
}

// FindActiveByID is used when creating new bills so removed tests cannot be selected.
func (r *TestRepository) FindActiveByID(ctx context.Context, id bson.ObjectID) (*models.Test, error) {
	var test models.Test
	if err := r.collection.FindOne(ctx, activeTestFilter(id)).Decode(&test); err != nil {
		return nil, err
	}
	return &test, nil
}

func (r *TestRepository) List(ctx context.Context) ([]models.Test, error) {
	findOptions := options.Find().SetSort(bson.D{{Key: "name", Value: 1}})
	cursor, err := r.collection.Find(ctx, bson.D{
		{Key: "isActive", Value: bson.D{{Key: "$ne", Value: false}}},
	}, findOptions)
	if err != nil {
		return nil, err
	}
	defer cursor.Close(ctx)

	tests := make([]models.Test, 0)
	if err := cursor.All(ctx, &tests); err != nil {
		return nil, err
	}
	return tests, nil
}

func activeTestFilter(id bson.ObjectID) bson.D {
	return bson.D{
		{Key: "_id", Value: id},
		{Key: "isActive", Value: bson.D{{Key: "$ne", Value: false}}},
	}
}
