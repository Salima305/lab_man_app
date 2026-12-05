package models

import "go.mongodb.org/mongo-driver/v2/bson"

type TestParameter struct {
	Name      string  `bson:"name" json:"name"`
	Unit      string  `bson:"unit" json:"unit"`
	MinNormal float64 `bson:"minNormal" json:"minNormal"`
	MaxNormal float64 `bson:"maxNormal" json:"maxNormal"`
}

type Test struct {
	ID         bson.ObjectID   `bson:"_id,omitempty" json:"id"`
	Code       string          `bson:"code" json:"code"`
	Name       string          `bson:"name" json:"name"`
	Category   string          `bson:"category" json:"category"`
	Price      float64         `bson:"price" json:"price"`
	Parameters []TestParameter `bson:"parameters" json:"parameters"`
}
