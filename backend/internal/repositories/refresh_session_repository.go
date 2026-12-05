package repositories

import (
	"context"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
	"lab-man-app/backend/internal/models"
	"time"
)

type RefreshSessionRepository struct{ collection *mongo.Collection }

func NewRefreshSessionRepository(db *mongo.Database) *RefreshSessionRepository {
	return &RefreshSessionRepository{collection: db.Collection("refresh_sessions")}
}
func (r *RefreshSessionRepository) EnsureIndexes(ctx context.Context) error {
	_, err := r.collection.Indexes().CreateMany(ctx, []mongo.IndexModel{
		{Keys: bson.D{{Key: "tokenHash", Value: 1}}, Options: options.Index().SetUnique(true)},
		{Keys: bson.D{{Key: "expiresAt", Value: 1}}, Options: options.Index().SetExpireAfterSeconds(0)},
		{Keys: bson.D{{Key: "userId", Value: 1}}},
	})
	return err
}
func (r *RefreshSessionRepository) Create(ctx context.Context, s *models.RefreshSession) error {
	_, err := r.collection.InsertOne(ctx, s)
	return err
}
func (r *RefreshSessionRepository) FindValid(ctx context.Context, hash string, now time.Time) (*models.RefreshSession, error) {
	var session models.RefreshSession
	err := r.collection.FindOne(ctx, bson.D{{Key: "tokenHash", Value: hash}, {Key: "expiresAt", Value: bson.D{{Key: "$gt", Value: now}}}}).Decode(&session)
	if err != nil {
		return nil, err
	}
	return &session, nil
}
func (r *RefreshSessionRepository) Rotate(ctx context.Context, oldHash string, next *models.RefreshSession, now time.Time) (bool, error) {
	result, err := r.collection.UpdateOne(ctx, bson.D{{Key: "tokenHash", Value: oldHash}, {Key: "expiresAt", Value: bson.D{{Key: "$gt", Value: now}}}}, bson.D{{Key: "$set", Value: bson.D{{Key: "tokenHash", Value: next.TokenHash}, {Key: "expiresAt", Value: next.ExpiresAt}, {Key: "createdAt", Value: next.CreatedAt}, {Key: "userId", Value: next.UserID}}}})
	if err != nil {
		return false, err
	}
	return result.MatchedCount == 1, nil
}
func (r *RefreshSessionRepository) Revoke(ctx context.Context, hash string) error {
	_, err := r.collection.DeleteOne(ctx, bson.D{{Key: "tokenHash", Value: hash}})
	return err
}
func (r *RefreshSessionRepository) RevokeAll(ctx context.Context, userID bson.ObjectID) error {
	_, err := r.collection.DeleteMany(ctx, bson.D{{Key: "userId", Value: userID}})
	return err
}
