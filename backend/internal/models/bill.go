package models

import (
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
)

type PaymentMode string

const (
	PaymentCash PaymentMode = "cash"
	PaymentUPI  PaymentMode = "upi"
	PaymentCard PaymentMode = "card"
)

type BillTest struct {
	TestID bson.ObjectID `bson:"testId" json:"testId"`
	Code   string        `bson:"code" json:"code"`
	Name   string        `bson:"name" json:"name"`
	Price  float64       `bson:"price" json:"price"`
}

type Bill struct {
	ID           bson.ObjectID `bson:"_id,omitempty" json:"id"`
	BillID       string        `bson:"billId" json:"billId"`
	PatientID    bson.ObjectID `bson:"patientId" json:"patientId"`
	PatientName  string        `bson:"patientName" json:"patientName"`
	PatientPhone string        `bson:"patientPhone" json:"patientPhone"`

	Tests       []BillTest `bson:"tests" json:"tests"`
	Subtotal    float64    `bson:"subtotal" json:"subtotal"`
	Discount    float64    `bson:"discount" json:"discount"`
	TotalAmount float64    `bson:"totalAmount" json:"totalAmount"`

	PaymentMode PaymentMode   `bson:"paymentMode" json:"paymentMode"`
	CreatedBy   bson.ObjectID `bson:"createdBy" json:"createdBy"`
	CreatedAt   time.Time     `bson:"createdAt" json:"createdAt"`
}
