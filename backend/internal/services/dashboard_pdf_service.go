package services

import (
	"bytes"
	"fmt"
	"time"

	"lab-man-app/backend/internal/models"

	"github.com/jung-kurt/gofpdf"
)

// GenerateDashboardPDF creates a PDF summary using the dashboard data.
func GenerateDashboardPDF(
	summary *models.DashboardSummary,
	startDate time.Time,
	endDate time.Time,
) ([]byte, error) {
	if summary == nil {
		return nil, fmt.Errorf("dashboard summary is required")
	}

	pdf := gofpdf.New("P", "mm", "A4", "")
	pdf.SetMargins(15, 15, 15)
	pdf.SetAutoPageBreak(true, 15)
	pdf.AddPage()

	// Document heading.
	pdf.SetFont("Arial", "B", 20)
	pdf.SetTextColor(20, 120, 110)
	pdf.CellFormat(
		0, 12,
		"LABORATORY MANAGEMENT",
		"", 1, "C", false, 0, "",
	)

	pdf.SetTextColor(0, 0, 0)
	pdf.SetFont("Arial", "B", 14)
	pdf.CellFormat(
		0, 9,
		"ADMIN DASHBOARD SUMMARY",
		"", 1, "C", false, 0, "",
	)

	pdf.Ln(3)

	// Reporting period.
	pdf.SetFont("Arial", "", 10)
	pdf.CellFormat(
		0, 7,
		fmt.Sprintf(
			"Reporting period: %s to %s",
			startDate.Format("02 Jan 2006"),
			endDate.AddDate(0, 0, -1).Format("02 Jan 2006"),
		),
		"", 1, "L", false, 0, "",
	)

	pdf.CellFormat(
		0, 7,
		"Reporting timezone: Asia/Kolkata",
		"", 1, "L", false, 0, "",
	)

	pdf.Ln(5)

	// Financial summary.
	pdf.SetFont("Arial", "B", 12)
	pdf.CellFormat(0, 8, "Financial Summary", "", 1, "L", false, 0, "")

	pdf.SetFont("Arial", "", 10)

	writePDFRow(pdf, "Lifetime billed revenue", formatPDFMoney(summary.TotalRevenue))
	writePDFRow(pdf, "Today's billed amount", formatPDFMoney(summary.TodayCollection))
	writePDFRow(pdf, "Selected-period billed revenue", formatPDFMoney(summary.PeriodRevenue))
	writePDFRow(pdf, "Bills in selected period", fmt.Sprintf("%d", summary.PeriodBills))
	writePDFRow(pdf, "Total bills", fmt.Sprintf("%d", summary.TotalBills))

	pdf.Ln(5)

	// Laboratory statistics.
	pdf.SetFont("Arial", "B", 12)
	pdf.CellFormat(0, 8, "Laboratory Statistics", "", 1, "L", false, 0, "")

	pdf.SetFont("Arial", "", 10)

	writePDFRow(pdf, "Registered patients", fmt.Sprintf("%d", summary.TotalPatients))
	writePDFRow(pdf, "Pending reports", fmt.Sprintf("%d", summary.PendingReports))
	writePDFRow(pdf, "Completed reports", fmt.Sprintf("%d", summary.CompletedReports))

	pdf.Ln(5)

	// Daily revenue table.
	pdf.SetFont("Arial", "B", 12)
	pdf.CellFormat(0, 8, "Daily Billed Revenue", "", 1, "L", false, 0, "")

	pdf.SetFont("Arial", "B", 9)
	pdf.SetFillColor(225, 242, 239)

	pdf.CellFormat(60, 8, "Date", "1", 0, "C", true, 0, "")
	pdf.CellFormat(60, 8, "Billed Revenue", "1", 1, "C", true, 0, "")

	pdf.SetFont("Arial", "", 9)

	for _, item := range summary.RevenueChart {
		pdf.CellFormat(60, 8, item.Date, "1", 0, "C", false, 0, "")
		pdf.CellFormat(
			60, 8,
			formatPDFMoney(item.Amount),
			"1", 1, "C", false, 0, "",
		)
	}

	pdf.Ln(5)

	// Popular laboratory tests.
	pdf.SetFont("Arial", "B", 12)
	pdf.CellFormat(0, 8, "Popular Laboratory Tests", "", 1, "L", false, 0, "")

	pdf.SetFont("Arial", "B", 9)
	pdf.SetFillColor(225, 242, 239)

	pdf.CellFormat(35, 8, "Test Code", "1", 0, "C", true, 0, "")
	pdf.CellFormat(95, 8, "Test Name", "1", 0, "C", true, 0, "")
	pdf.CellFormat(40, 8, "Orders", "1", 1, "C", true, 0, "")

	pdf.SetFont("Arial", "", 9)

	for _, test := range summary.PopularTests {
		pdf.CellFormat(35, 8, test.Code, "1", 0, "C", false, 0, "")
		pdf.CellFormat(95, 8, test.Name, "1", 0, "L", false, 0, "")
		pdf.CellFormat(40, 8, fmt.Sprintf("%d", test.Count), "1", 1, "C", false, 0, "")
	}

	// Footer.
	pdf.SetY(-20)
	pdf.SetFont("Arial", "I", 8)
	pdf.SetTextColor(100, 100, 100)
	pdf.CellFormat(
		0, 8,
		"Generated on "+time.Now().In(mustIndiaLocation()).Format("02 Jan 2006 15:04 IST"),
		"", 0, "C", false, 0, "",
	)

	var output bytes.Buffer

	if err := pdf.Output(&output); err != nil {
		return nil, fmt.Errorf("generate dashboard PDF: %w", err)
	}

	return output.Bytes(), nil
}

func writePDFRow(pdf *gofpdf.Fpdf, label, value string) {
	pdf.CellFormat(90, 7, label, "", 0, "L", false, 0, "")
	pdf.CellFormat(0, 7, value, "", 1, "L", false, 0, "")
}

func formatPDFMoney(value float64) string {
	return fmt.Sprintf("INR %.2f", value)
}

func mustIndiaLocation() *time.Location {
	location, err := time.LoadLocation("Asia/Kolkata")
	if err != nil {
		return time.FixedZone("IST", 5*60*60+30*60)
	}
	return location
}
