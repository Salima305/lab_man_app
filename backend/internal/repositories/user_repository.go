package repositories

import (
	"context"
	"time"

	"lab-man-app/backend/internal/models"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type UserRepository struct {
	collection *mongo.Collection
}

func NewUserRepository(db *mongo.Database) *UserRepository {
	return &UserRepository{
		collection: db.Collection("users"),
	}
}

func (r *UserRepository) EnsureIndexes(ctx context.Context) error {
	_, err := r.collection.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys: bson.D{
			{Key: "email", Value: 1},
		},
		Options: options.Index().SetUnique(true),
	})
	if err != nil {
		return err
	}

	_, err = r.collection.Indexes().CreateOne(ctx, mongo.IndexModel{
		Keys: bson.D{
			{Key: "googleSub", Value: 1},
		},
		Options: options.Index().SetUnique(true).SetSparse(true),
	})

	return err
}

func (r *UserRepository) FindByEmail(
	ctx context.Context,
	email string,
) (*models.User, error) {
	var user models.User

	err := r.collection.FindOne(ctx, bson.D{
		{Key: "email", Value: email},
	}).Decode(&user)

	if err != nil {
		return nil, err
	}

	return &user, nil
}

func (r *UserRepository) FindByID(
	ctx context.Context,
	userID bson.ObjectID,
) (*models.User, error) {
	var user models.User
	err := r.collection.FindOne(ctx, bson.D{
		{Key: "_id", Value: userID},
		{Key: "isActive", Value: true},
	}).Decode(&user)
	if err != nil {
		return nil, err
	}
	return &user, nil
}

func (r *UserRepository) UpdateName(
	ctx context.Context,
	userID bson.ObjectID,
	name string,
) error {
	result, err := r.collection.UpdateOne(
		ctx,
		bson.D{
			{Key: "_id", Value: userID},
			{Key: "isActive", Value: true},
		},
		bson.D{{Key: "$set", Value: bson.D{{Key: "name", Value: name}}}},
	)
	if err != nil {
		return err
	}
	if result.MatchedCount == 0 {
		return mongo.ErrNoDocuments
	}
	return nil
}

func (r *UserRepository) FindByGoogleSub(
	ctx context.Context,
	googleSub string,
) (*models.User, error) {
	var user models.User

	err := r.collection.FindOne(ctx, bson.D{
		{Key: "googleSub", Value: googleSub},
	}).Decode(&user)

	if err != nil {
		return nil, err
	}

	return &user, nil
}

func (r *UserRepository) Create(
	ctx context.Context,
	user *models.User,
) error {
	_, err := r.collection.InsertOne(ctx, user)
	return err
}

func (r *UserRepository) SetInvitation(
	ctx context.Context,
	userID bson.ObjectID,
	tokenHash string,
	expiresAt time.Time,
) error {
	_, err := r.collection.UpdateOne(
		ctx,
		bson.D{
			{Key: "_id", Value: userID},
		},
		bson.D{
			{Key: "$set", Value: bson.D{
				{Key: "invitationTokenHash", Value: tokenHash},
				{Key: "invitationExpiresAt", Value: expiresAt},
			}},
		},
	)

	return err
}

func (r *UserRepository) ActivateByInvitation(
	ctx context.Context,
	tokenHash string,
	passwordHash string,
	now time.Time,
) (bool, error) {
	result, err := r.collection.UpdateOne(
		ctx,
		bson.D{
			{Key: "invitationTokenHash", Value: tokenHash},
			{Key: "invitationExpiresAt", Value: bson.D{
				{Key: "$gt", Value: now},
			}},
			{Key: "isActive", Value: false},
		},
		bson.D{
			{Key: "$set", Value: bson.D{
				{Key: "passwordHash", Value: passwordHash},
				{Key: "isActive", Value: true},
			}},
			{Key: "$unset", Value: bson.D{
				{Key: "invitationTokenHash", Value: ""},
				{Key: "invitationExpiresAt", Value: ""},
			}},
		},
	)

	if err != nil {
		return false, err
	}

	return result.MatchedCount == 1, nil
}

func (r *UserRepository) SetPasswordResetOTP(
	ctx context.Context,
	email string,
	otpHash string,
	expiresAt time.Time,
) (bool, error) {
	result, err := r.collection.UpdateOne(
		ctx,
		bson.D{
			{Key: "email", Value: email},
			{Key: "isActive", Value: true},
		},
		bson.D{
			{Key: "$set", Value: bson.D{
				{Key: "passwordResetOTPHash", Value: otpHash},
				{Key: "passwordResetOTPExpiresAt", Value: expiresAt},
				{Key: "passwordResetOTPAttempts", Value: 0},
			}},
		},
	)

	if err != nil {
		return false, err
	}

	return result.MatchedCount == 1, nil
}

func (r *UserRepository) IncrementPasswordResetAttempts(
	ctx context.Context,
	email string,
) error {
	_, err := r.collection.UpdateOne(
		ctx,
		bson.D{
			{Key: "email", Value: email},
			{Key: "passwordResetOTPHash", Value: bson.D{
				{Key: "$exists", Value: true},
			}},
		},
		bson.D{
			{Key: "$inc", Value: bson.D{
				{Key: "passwordResetOTPAttempts", Value: 1},
			}},
		},
	)

	return err
}

func (r *UserRepository) ResetPasswordByOTP(
	ctx context.Context,
	email string,
	otpHash string,
	newPasswordHash string,
	now time.Time,
) (bool, error) {
	result, err := r.collection.UpdateOne(
		ctx,
		bson.D{
			{Key: "email", Value: email},
			{Key: "isActive", Value: true},
			{Key: "passwordResetOTPHash", Value: otpHash},
			{Key: "passwordResetOTPExpiresAt", Value: bson.D{
				{Key: "$gt", Value: now},
			}},
			{Key: "passwordResetOTPAttempts", Value: bson.D{
				{Key: "$lt", Value: 5},
			}},
		},
		bson.D{
			{Key: "$set", Value: bson.D{
				{Key: "passwordHash", Value: newPasswordHash},
				{Key: "passwordResetOTPAttempts", Value: 0},
			}},
			{Key: "$unset", Value: bson.D{
				{Key: "passwordResetOTPHash", Value: ""},
				{Key: "passwordResetOTPExpiresAt", Value: ""},
			}},
		},
	)

	if err != nil {
		return false, err
	}

	return result.MatchedCount == 1, nil
}

func (r *UserRepository) LinkGoogleSub(
	ctx context.Context,
	userID bson.ObjectID,
	googleSub string,
) error {
	_, err := r.collection.UpdateOne(
		ctx,
		bson.D{
			{Key: "_id", Value: userID},
			{Key: "googleSub", Value: bson.D{
				{Key: "$exists", Value: false},
			}},
		},
		bson.D{
			{Key: "$set", Value: bson.D{
				{Key: "googleSub", Value: googleSub},
			}},
		},
	)

	return err
}
