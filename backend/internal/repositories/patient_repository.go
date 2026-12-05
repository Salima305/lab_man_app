package repositories

import (
	"context"

	"lab-man-app/backend/internal/models"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type PatientRepository struct {
	collection *mongo.Collection
}

func NewPatientRepository(db *mongo.Database) *PatientRepository {
	return &PatientRepository{
		collection: db.Collection("patients"),
	}
}

func (r *PatientRepository) EnsureIndexes(ctx context.Context) error {
	_, err := r.collection.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys: bson.D{
			{Key: "patientId", Value: 1},
		},
		Options: options.Index().SetUnique(true),
	})

	if err != nil {
		return err
	}

	_, err = r.collection.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys: bson.D{
			{Key: "phone", Value: 1},
		},
	})

	return err
}

func (r *PatientRepository) Create(ctx context.Context, patient *models.Patient) error {
	_, err := r.collection.InsertOne(ctx, patient)
	return err
}

func (r *PatientRepository) FindByID(
	ctx context.Context,
	id bson.ObjectID,
) (*models.Patient, error) {
	var patient models.Patient

	err := r.collection.FindOne(ctx, bson.D{
		{Key: "_id", Value: id},
	}).Decode(&patient)

	if err != nil {
		return nil, err
	}

	return &patient, nil
}

func (r *PatientRepository) FindByPhone(
	ctx context.Context,
	phone string,
) ([]models.Patient, error) {
	cursor, err := r.collection.Find(ctx, bson.D{
		{Key: "phone", Value: phone},
	}, options.Find().SetSort(bson.D{
		{Key: "name", Value: 1},
	}))

	if err != nil {
		return nil, err
	}
	defer cursor.Close(ctx)

	var patients []models.Patient

	if err := cursor.All(ctx, &patients); err != nil {
		return nil, err
	}

	return patients, nil
}

func (r *PatientRepository) FindByPhonePaginated(
	ctx context.Context,
	phone string,
	page int64,
	limit int64,
) ([]models.Patient, int64, error) {
	filter := bson.D{
		{Key: "phone", Value: phone},
	}

	total, err := r.collection.CountDocuments(ctx, filter)
	if err != nil {
		return nil, 0, err
	}

	skip := (page - 1) * limit

	cursor, err := r.collection.Find(
		ctx,
		filter,
		options.Find().
			SetSort(bson.D{
				{Key: "name", Value: 1},
			}).
			SetSkip(skip).
			SetLimit(limit),
	)
	if err != nil {
		return nil, 0, err
	}
	defer cursor.Close(ctx)

	var patients []models.Patient

	if err := cursor.All(ctx, &patients); err != nil {
		return nil, 0, err
	}

	return patients, total, nil
}
