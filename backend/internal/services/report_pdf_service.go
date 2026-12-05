package services

import (
	"bytes"
	"fmt"
	"github.com/jung-kurt/gofpdf"
	"lab-man-app/backend/internal/models"
	"strings"
	"time"
)

// GenerateReportPDF creates a printable clinical-style result report from stored report data.
func GenerateReportPDF(report *models.Report) ([]byte, error) {
	if report == nil {
		return nil, fmt.Errorf("report is required")
	}
	if report.Status != models.ReportCompleted {
		return nil, ErrReportNotCompleted
	}
	pdf := gofpdf.New("P", "mm", "A4", "")
	pdf.SetMargins(15, 15, 15)
	pdf.SetAutoPageBreak(true, 22)
	pdf.SetFooterFunc(func() {
		pdf.SetY(-17)
		pdf.SetFont("Arial", "", 8)
		pdf.SetTextColor(100, 110, 120)
		pdf.CellFormat(0, 5, "Laboratory report | Page "+fmt.Sprint(pdf.PageNo()), "", 0, "C", false, 0, "")
	})
	pdf.AddPage()
	pdf.SetFillColor(18, 91, 99)
	pdf.Rect(15, 15, 180, 28, "F")
	pdf.SetXY(21, 20)
	pdf.SetFont("Arial", "B", 16)
	pdf.SetTextColor(255, 255, 255)
	pdf.CellFormat(168, 8, "LABORATORY TEST REPORT", "", 1, "L", false, 0, "")
	pdf.SetX(21)
	pdf.SetFont("Arial", "", 9)
	pdf.CellFormat(168, 6, "CONFIDENTIAL PATIENT RESULT", "", 1, "L", false, 0, "")
	pdf.SetTextColor(30, 42, 52)
	pdf.SetY(50)
	section(pdf, "PATIENT DETAILS")
	patientRows := [][2]string{{"Patient name", nonempty(report.PatientName)}, {"Patient ID", nonempty(report.PatientNumber)}, {"Age / gender", ageGender(report.PatientAge, string(report.PatientGender))}, {"Contact number", nonempty(report.PatientPhone)}}
	drawDetails(pdf, patientRows)
	pdf.Ln(5)
	section(pdf, "REPORT DETAILS")
	completedAt := report.CreatedAt
	if report.CompletedAt != nil {
		completedAt = *report.CompletedAt
	}
	drawDetails(pdf, [][2]string{{"Report ID", report.ID.Hex()}, {"Bill number", nonempty(report.BillNumber)}, {"Test code", nonempty(report.TestCode)}, {"Test name", nonempty(report.TestName)},
		{"Category", nonempty(report.TestCategory)}, {"Reported on", completedAt.In(reportLocation()).Format("02 Jan 2006, 03:04 PM IST")}})
	pdf.Ln(6)
	section(pdf, "RESULTS")
	widths := []float64{48, 27, 24, 55, 26}
	headers := []string{"Investigation", "Result", "Unit", "Reference interval", "Flag"}
	pdf.SetFont("Arial", "B", 8)
	pdf.SetFillColor(231, 242, 241)
	pdf.SetTextColor(30, 55, 60)
	for i, h := range headers {
		pdf.CellFormat(widths[i], 9, h, "1", 0, "C", true, 0, "")
	}
	pdf.Ln(-1)
	for i, param := range report.Parameters {
		if i%2 == 1 {
			pdf.SetFillColor(248, 250, 250)
		} else {
			pdf.SetFillColor(255, 255, 255)
		}
		value := "—"
		if param.Value != nil {
			value = fmt.Sprintf("%.2f", *param.Value)
		}
		flag := strings.TrimSpace(param.Flag)
		if flag == "" {
			flag = "—"
		}
		row := []string{param.Name, value, param.Unit, fmt.Sprintf("%.2f - %.2f", param.MinNormal, param.MaxNormal), flag}
		pdf.SetFont("Arial", "", 8)
		pdf.SetTextColor(35, 45, 55)
		for j, cell := range row {
			if j == 4 && flag != "—" {
				pdf.SetTextColor(180, 65, 45)
				pdf.SetFont("Arial", "B", 8)
			}
			pdf.CellFormat(widths[j], 9, cell, "1", 0, "C", true, 0, "")
			pdf.SetTextColor(35, 45, 55)
			pdf.SetFont("Arial", "", 8)
		}
		pdf.Ln(-1)
	}
	if strings.TrimSpace(report.Remarks) != "" {
		pdf.Ln(6)
		section(pdf, "LABORATORY REMARKS")
		pdf.SetFont("Arial", "", 9)
		pdf.SetTextColor(40, 50, 60)
		pdf.MultiCell(180, 5, report.Remarks, "", "L", false)
	}
	pdf.Ln(8)
	pdf.SetFont("Arial", "I", 8)
	pdf.SetTextColor(100, 110, 120)
	pdf.MultiCell(180, 4, "Reference intervals are shown as recorded for this test. Results should be interpreted by a qualified healthcare professional in the context of the patient's clinical condition.", "", "L", false)
	pdf.Ln(5)
	pdf.SetFont("Arial", "", 9)
	pdf.SetTextColor(50, 60, 70)
	pdf.CellFormat(90, 6, "Authorized signatory: ____________________", "", 0, "L", false, 0, "")
	pdf.CellFormat(90, 6, "Generated: "+time.Now().In(reportLocation()).Format("02 Jan 2006, 03:04 PM IST"), "", 1, "R", false, 0, "")
	var out bytes.Buffer
	if err := pdf.Output(&out); err != nil {
		return nil, fmt.Errorf("generate report PDF: %w", err)
	}
	return out.Bytes(), nil
}
func section(pdf *gofpdf.Fpdf, title string) {
	pdf.SetFont("Arial", "B", 9)
	pdf.SetTextColor(18, 91, 99)
	pdf.CellFormat(0, 7, title, "", 1, "L", false, 0, "")
	pdf.SetDrawColor(210, 223, 224)
	y := pdf.GetY()
	pdf.Line(15, y, 195, y)
	pdf.Ln(2)
}
func drawDetails(pdf *gofpdf.Fpdf, rows [][2]string) {
	for i := 0; i < len(rows); i += 2 {
		pdf.SetFont("Arial", "B", 8)
		pdf.SetTextColor(90, 102, 110)
		pdf.CellFormat(30, 7, rows[i][0], "", 0, "L", false, 0, "")
		pdf.SetFont("Arial", "", 9)
		pdf.SetTextColor(35, 45, 55)
		pdf.CellFormat(58, 7, rows[i][1], "", 0, "L", false, 0, "")
		if i+1 < len(rows) {
			pdf.SetFont("Arial", "B", 8)
			pdf.SetTextColor(90, 102, 110)
			pdf.CellFormat(30, 7, rows[i+1][0], "", 0, "L", false, 0, "")
			pdf.SetFont("Arial", "", 9)
			pdf.SetTextColor(35, 45, 55)
			pdf.CellFormat(62, 7, rows[i+1][1], "", 1, "L", false, 0, "")
		} else {
			pdf.Ln(7)
		}
	}
}
func ageGender(age int, gender string) string {
	if age <= 0 {
		if gender == "" {
			return "Not recorded"
		}
		return strings.Title(gender)
	}
	if gender == "" {
		return fmt.Sprintf("%d years", age)
	}
	return fmt.Sprintf("%d years / %s", age, strings.Title(gender))
}
func nonempty(value string) string {
	if strings.TrimSpace(value) == "" {
		return "Not recorded"
	}
	return value
}
func reportLocation() *time.Location {
	loc, err := time.LoadLocation("Asia/Kolkata")
	if err != nil {
		return time.FixedZone("IST", 5*3600+30*60)
	}
	return loc
}
