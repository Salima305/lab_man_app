package models

import (
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
)

// ReportDownload stores a hashed, time-limited patient download token.
type ReportDownload struct {
	ID        bson.ObjectID `bson:"_id,omitempty"`
	ReportID  bson.ObjectID `bson:"reportId"`
	TokenHash string        `bson:"tokenHash"`
	ExpiresAt time.Time     `bson:"expiresAt"`
	CreatedAt time.Time     `bson:"createdAt"`
}
