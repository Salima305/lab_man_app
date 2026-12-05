package repositories

import (
	"context"
	"time"

	"lab-man-app/backend/internal/models"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

// DashboardRepository performs database queries for the Admin Dashboard.
type DashboardRepository struct {
	bills    *mongo.Collection
	patients *mongo.Collection
	reports  *mongo.Collection
}

// NewDashboardRepository creates a DashboardRepository.
func NewDashboardRepository(db *mongo.Database) *DashboardRepository {
	return &DashboardRepository{
		bills:    db.Collection("bills"),
		patients: db.Collection("patients"),
		reports:  db.Collection("reports"),
	}
}

// GetSummary retrieves the data required by the Admin Dashboard.
func (r *DashboardRepository) GetSummary(
	ctx context.Context,
	startDate time.Time,
	endDate time.Time,
) (*models.DashboardSummary, error) {
	location, err := time.LoadLocation("Asia/Kolkata")
	if err != nil {
		return nil, err
	}

	summary := &models.DashboardSummary{
		RecentBills:         []models.Bill{},
		RecentReports:       []models.Report{},
		PopularTests:        []models.PopularTest{},
		RevenueChart:        []models.RevenueData{},
		MonthlyRevenueChart: []models.RevenueData{},
	}

	// Count all bills.
	totalBills, err := r.bills.CountDocuments(ctx, bson.D{})
	if err != nil {
		return nil, err
	}
	summary.TotalBills = totalBills

	// Count all registered patients.
	totalPatients, err := r.patients.CountDocuments(ctx, bson.D{})
	if err != nil {
		return nil, err
	}
	summary.TotalPatients = totalPatients

	// Calculate lifetime billed revenue.
	lifetimePipeline := mongo.Pipeline{
		{{Key: "$group", Value: bson.D{
			{Key: "_id", Value: nil},
			{Key: "total", Value: bson.D{
				{Key: "$sum", Value: "$totalAmount"},
			}},
		}}},
	}

	lifetimeCursor, err := r.bills.Aggregate(ctx, lifetimePipeline)
	if err != nil {
		return nil, err
	}
	defer lifetimeCursor.Close(ctx)

	var lifetimeResult []struct {
		Total float64 `bson:"total"`
	}

	if err := lifetimeCursor.All(ctx, &lifetimeResult); err != nil {
		return nil, err
	}

	if len(lifetimeResult) > 0 {
		summary.TotalRevenue = lifetimeResult[0].Total
	}

	// Calculate today's billed amount using the Indian timezone.
	now := time.Now().In(location)
	todayStart := time.Date(
		now.Year(), now.Month(), now.Day(),
		0, 0, 0, 0, location,
	)
	tomorrowStart := todayStart.AddDate(0, 0, 1)

	todayPipeline := mongo.Pipeline{
		{{Key: "$match", Value: bson.D{
			{Key: "createdAt", Value: bson.D{
				{Key: "$gte", Value: todayStart},
				{Key: "$lt", Value: tomorrowStart},
			}},
		}}},
		{{Key: "$group", Value: bson.D{
			{Key: "_id", Value: nil},
			{Key: "total", Value: bson.D{
				{Key: "$sum", Value: "$totalAmount"},
			}},
		}}},
	}

	todayCursor, err := r.bills.Aggregate(ctx, todayPipeline)
	if err != nil {
		return nil, err
	}
	defer todayCursor.Close(ctx)

	var todayResult []struct {
		Total float64 `bson:"total"`
	}

	if err := todayCursor.All(ctx, &todayResult); err != nil {
		return nil, err
	}

	if len(todayResult) > 0 {
		summary.TodayCollection = todayResult[0].Total
	}

	// Calculate billed revenue and bill count for the selected period.
	periodMatch := bson.D{
		{Key: "createdAt", Value: bson.D{
			{Key: "$gte", Value: startDate},
			{Key: "$lt", Value: endDate},
		}},
	}

	periodPipeline := mongo.Pipeline{
		{{Key: "$match", Value: periodMatch}},
		{{Key: "$group", Value: bson.D{
			{Key: "_id", Value: nil},
			{Key: "revenue", Value: bson.D{
				{Key: "$sum", Value: "$totalAmount"},
			}},
			{Key: "billCount", Value: bson.D{
				{Key: "$sum", Value: 1},
			}},
		}}},
	}

	periodCursor, err := r.bills.Aggregate(ctx, periodPipeline)
	if err != nil {
		return nil, err
	}
	defer periodCursor.Close(ctx)

	var periodResult []struct {
		Revenue   float64 `bson:"revenue"`
		BillCount int64   `bson:"billCount"`
	}

	if err := periodCursor.All(ctx, &periodResult); err != nil {
		return nil, err
	}

	if len(periodResult) > 0 {
		summary.PeriodRevenue = periodResult[0].Revenue
		summary.PeriodBills = periodResult[0].BillCount
	}

	// Calculate daily billed revenue for the chart.
	chartPipeline := mongo.Pipeline{
		{{Key: "$match", Value: periodMatch}},
		{{Key: "$group", Value: bson.D{
			{Key: "_id", Value: bson.D{
				{Key: "$dateToString", Value: bson.D{
					{Key: "format", Value: "%Y-%m-%d"},
					{Key: "date", Value: "$createdAt"},
					{Key: "timezone", Value: "Asia/Kolkata"},
				}},
			}},
			{Key: "amount", Value: bson.D{
				{Key: "$sum", Value: "$totalAmount"},
			}},
		}}},
		{{Key: "$sort", Value: bson.D{
			{Key: "_id", Value: 1},
		}}},
	}

	chartCursor, err := r.bills.Aggregate(ctx, chartPipeline)
	if err != nil {
		return nil, err
	}
	defer chartCursor.Close(ctx)

	var chartResults []struct {
		Date   string  `bson:"_id"`
		Amount float64 `bson:"amount"`
	}

	if err := chartCursor.All(ctx, &chartResults); err != nil {
		return nil, err
	}

	// Map database results by date.
	amountByDate := make(map[string]float64, len(chartResults))
	for _, item := range chartResults {
		amountByDate[item.Date] = item.Amount
	}

	// Include dates with zero revenue so the chart has continuous dates.
	for day := startDate.In(location); day.Before(endDate.In(location)); day = day.AddDate(0, 0, 1) {
		dateKey := day.Format("2006-01-02")

		summary.RevenueChart = append(
			summary.RevenueChart,
			models.RevenueData{
				Date:   dateKey,
				Amount: amountByDate[dateKey],
			},
		)
	}

	// Calculate monthly billed revenue for the selected period.
	monthlyPipeline := mongo.Pipeline{
		{{Key: "$match", Value: periodMatch}},
		{{Key: "$group", Value: bson.D{
			{Key: "_id", Value: bson.D{
				{Key: "$dateToString", Value: bson.D{
					{Key: "format", Value: "%Y-%m"},
					{Key: "date", Value: "$createdAt"},
					{Key: "timezone", Value: "Asia/Kolkata"},
				}},
			}},
			{Key: "amount", Value: bson.D{
				{Key: "$sum", Value: "$totalAmount"},
			}},
		}}},
		{{Key: "$sort", Value: bson.D{
			{Key: "_id", Value: 1},
		}}},
	}

	monthlyCursor, err := r.bills.Aggregate(ctx, monthlyPipeline)
	if err != nil {
		return nil, err
	}
	defer monthlyCursor.Close(ctx)

	var monthlyResults []struct {
		Month  string  `bson:"_id"`
		Amount float64 `bson:"amount"`
	}

	if err := monthlyCursor.All(ctx, &monthlyResults); err != nil {
		return nil, err
	}

	// Map database results by month.
	amountByMonth := make(map[string]float64, len(monthlyResults))
	for _, item := range monthlyResults {
		amountByMonth[item.Month] = item.Amount
	}

	// Include months with zero revenue.
	firstMonth := time.Date(
		startDate.In(location).Year(),
		startDate.In(location).Month(),
		1, 0, 0, 0, 0,
		location,
	)

	for month := firstMonth; month.Before(endDate.In(location)); month = month.AddDate(0, 1, 0) {
		monthKey := month.Format("2006-01")

		summary.MonthlyRevenueChart = append(
			summary.MonthlyRevenueChart,
			models.RevenueData{
				Date:   monthKey,
				Amount: amountByMonth[monthKey],
			},
		)
	}

	// Count reports that are not yet completed.
	pendingReports, err := r.reports.CountDocuments(ctx, bson.D{
		{Key: "status", Value: bson.D{
			{Key: "$in", Value: bson.A{
				models.ReportPending,
				models.ReportDraft,
			}},
		}},
	})
	if err != nil {
		return nil, err
	}
	summary.PendingReports = pendingReports

	// Count completed reports.
	completedReports, err := r.reports.CountDocuments(ctx, bson.D{
		{Key: "status", Value: models.ReportCompleted},
	})
	if err != nil {
		return nil, err
	}
	summary.CompletedReports = completedReports

	// Retrieve the five most recent bills.
	billCursor, err := r.bills.Find(
		ctx,
		bson.D{},
		options.Find().
			SetSort(bson.D{{Key: "createdAt", Value: -1}}).
			SetLimit(5),
	)
	if err != nil {
		return nil, err
	}
	defer billCursor.Close(ctx)

	if err := billCursor.All(ctx, &summary.RecentBills); err != nil {
		return nil, err
	}

	// Retrieve the five most recently completed reports.
	reportCursor, err := r.reports.Find(
		ctx,
		bson.D{
			{Key: "status", Value: models.ReportCompleted},
		},
		options.Find().
			SetSort(bson.D{{Key: "completedAt", Value: -1}}).
			SetLimit(5),
	)
	if err != nil {
		return nil, err
	}
	defer reportCursor.Close(ctx)

	if err := reportCursor.All(ctx, &summary.RecentReports); err != nil {
		return nil, err
	}

	// Find the five most frequently billed tests.
	popularTestsPipeline := mongo.Pipeline{
		{{Key: "$unwind", Value: "$tests"}},
		{{Key: "$group", Value: bson.D{
			{Key: "_id", Value: "$tests.testId"},
			{Key: "code", Value: bson.D{
				{Key: "$first", Value: "$tests.code"},
			}},
			{Key: "name", Value: bson.D{
				{Key: "$first", Value: "$tests.name"},
			}},
			{Key: "count", Value: bson.D{
				{Key: "$sum", Value: 1},
			}},
		}}},
		{{Key: "$sort", Value: bson.D{
			{Key: "count", Value: -1},
		}}},
		{{Key: "$limit", Value: 5}},
	}

	popularCursor, err := r.bills.Aggregate(ctx, popularTestsPipeline)
	if err != nil {
		return nil, err
	}
	defer popularCursor.Close(ctx)

	if err := popularCursor.All(ctx, &summary.PopularTests); err != nil {
		return nil, err
	}

	return summary, nil
}
