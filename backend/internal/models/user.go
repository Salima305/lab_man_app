package models

import (
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
)

type UserRole string

const (
	RoleAdmin UserRole = "admin"
	RoleStaff UserRole = "staff"
)

type User struct {
	ID           bson.ObjectID `bson:"_id,omitempty" json:"id"`
	Name         string        `bson:"name" json:"name"`
	Email        string        `bson:"email" json:"email"`
	PasswordHash string        `bson:"passwordHash" json:"-"`

	Role     UserRole `bson:"role" json:"role"`
	IsActive bool     `bson:"isActive" json:"isActive"`

	// Staff invitation
	InvitationTokenHash string     `bson:"invitationTokenHash,omitempty" json:"-"`
	InvitationExpiresAt *time.Time `bson:"invitationExpiresAt,omitempty" json:"-"`

	// Password reset
	PasswordResetOTPHash      string     `bson:"passwordResetOTPHash,omitempty" json:"-"`
	PasswordResetOTPExpiresAt *time.Time `bson:"passwordResetOTPExpiresAt,omitempty" json:"-"`
	PasswordResetOTPAttempts  int        `bson:"passwordResetOTPAttempts,omitempty" json:"-"`

	// Google Sign-In
	GoogleSub string `bson:"googleSub,omitempty" json:"-"`

	CreatedAt time.Time `bson:"createdAt" json:"createdAt"`
}
