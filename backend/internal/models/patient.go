package models

import (
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
)

type PatientGender string

const (
	GenderMale   PatientGender = "male"
	GenderFemale PatientGender = "female"
	GenderOther  PatientGender = "other"
)

type Patient struct {
	ID        bson.ObjectID `bson:"_id,omitempty" json:"id"`
	PatientID string        `bson:"patientId" json:"patientId"`
	Name      string        `bson:"name" json:"name"`
	Age       int           `bson:"age" json:"age"`
	Gender    PatientGender `bson:"gender" json:"gender"`
	Phone     string        `bson:"phone" json:"phone"`
	CreatedAt time.Time     `bson:"createdAt" json:"createdAt"`
}
