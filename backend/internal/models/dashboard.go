package models

import (
	"go.mongodb.org/mongo-driver/v2/bson"
)

// DashboardSummary contains the data displayed on the Admin Dashboard.
type DashboardSummary struct {
	TotalRevenue        float64       `json:"totalRevenue"`
	TodayCollection     float64       `json:"todayCollection"`
	TotalBills          int64         `json:"totalBills"`
	TotalPatients       int64         `json:"totalPatients"`
	PendingReports      int64         `json:"pendingReports"`
	CompletedReports    int64         `json:"completedReports"`
	PeriodRevenue       float64       `json:"periodRevenue"`
	PeriodBills         int64         `json:"periodBills"`
	RevenueChart        []RevenueData `json:"revenueChart"`
	MonthlyRevenueChart []RevenueData `json:"monthlyRevenueChart"`
	RecentBills         []Bill        `json:"recentBills"`
	RecentReports       []Report      `json:"recentReports"`
	PopularTests        []PopularTest `json:"popularTests"`
}

// RevenueData represents billed revenue for a specific day or month.
type RevenueData struct {
	Date   string  `json:"date"`
	Amount float64 `json:"amount"`
}

// PopularTest represents a frequently billed laboratory test.
type PopularTest struct {
	TestID bson.ObjectID `bson:"_id" json:"testId"`
	Code   string        `json:"code"`
	Name   string        `json:"name"`
	Count  int64         `json:"count"`
}
