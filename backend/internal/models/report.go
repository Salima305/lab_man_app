package models

import (
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
)

type ReportStatus string

const (
	ReportPending   ReportStatus = "pending"
	ReportDraft     ReportStatus = "draft"
	ReportCompleted ReportStatus = "completed"
)

type ReportParameter struct {
	Name      string   `bson:"name" json:"name"`
	Value     *float64 `bson:"value,omitempty" json:"value"`
	Unit      string   `bson:"unit" json:"unit"`
	MinNormal float64  `bson:"minNormal" json:"minNormal"`
	MaxNormal float64  `bson:"maxNormal" json:"maxNormal"`
	Flag      string   `bson:"flag" json:"flag"`
}

type Report struct {
	ID            bson.ObjectID     `bson:"_id,omitempty" json:"id"`
	BillID        bson.ObjectID     `bson:"billId" json:"billId"`
	PatientID     bson.ObjectID     `bson:"patientId" json:"patientId"`
	TestID        bson.ObjectID     `bson:"testId" json:"testId"`
	BillNumber    string            `bson:"billNumber" json:"billNumber"`
	PatientName   string            `bson:"patientName" json:"patientName"`
	PatientNumber string            `bson:"patientNumber,omitempty" json:"patientNumber,omitempty"`
	PatientAge    int               `bson:"patientAge,omitempty" json:"patientAge,omitempty"`
	PatientGender PatientGender     `bson:"patientGender,omitempty" json:"patientGender,omitempty"`
	PatientPhone  string            `bson:"patientPhone,omitempty" json:"patientPhone,omitempty"`
	TestCode      string            `bson:"testCode,omitempty" json:"testCode,omitempty"`
	TestCategory  string            `bson:"testCategory,omitempty" json:"testCategory,omitempty"`
	TestName      string            `bson:"testName" json:"testName"`
	Parameters    []ReportParameter `bson:"parameters" json:"parameters"`
	Remarks       string            `bson:"remarks" json:"remarks"`
	Status        ReportStatus      `bson:"status" json:"status"`
	CreatedBy     bson.ObjectID     `bson:"createdBy" json:"createdBy"`
	UpdatedAt     time.Time         `bson:"updatedAt" json:"updatedAt"`
	CreatedAt     time.Time         `bson:"createdAt" json:"createdAt"`
	CompletedAt   *time.Time        `bson:"completedAt,omitempty" json:"completedAt,omitempty"`
}
