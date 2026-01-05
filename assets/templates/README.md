# Excel Import Templates

This folder contains CSV template files that can be opened in Excel and saved as .xlsx files for importing teachers and students.

## How to Use:

1. **Open the CSV file in Excel:**
   - Double-click `student_import_template.csv` or `teacher_import_template.csv`
   - The file will open in Excel (or your default spreadsheet application)

2. **Save as Excel format:**
   - In Excel: File → Save As → Choose "Excel Workbook (.xlsx)" format
   - Save the file with a new name (e.g., `my_students.xlsx`)

3. **Fill in your data:**
   - Replace the sample data with your actual student/teacher information
   - Keep the header row (first row) as is
   - Add more rows for additional students/teachers

4. **Import in the application:**
   - Open the Add Student or Add Teacher dialog
   - Click "Import from Excel" button
   - Select your .xlsx file
   - The system will import all valid rows

## Student Template Columns:

- **Name** (Required): Student's full name
- **Password** (Optional, default: 123456): Login password (minimum 6 characters)
- **Roll Number** (Optional): Student's roll number
- **Phone** (Optional): Phone number with country code (e.g., +91 9876543210)
- **Country** (Optional): Country name (e.g., India)
- **State** (Optional): State/Province name
- **District** (Optional): District name
- **Address** (Optional): Full address
- **Pincode** (Optional): Postal/ZIP code
- **Enrolled Class** (Optional): Class ID or name (e.g., Class 8)

## Teacher Template Columns:

- **Name** (Required): Teacher's full name
- **Email** (Required): Valid email address
- **Password** (Optional, default: 123456): Login password (minimum 4 characters)
- **Phone** (Optional): Phone number with country code
- **Country** (Optional): Country name
- **State** (Optional): State/Province name
- **District** (Optional): District name
- **Address** (Optional): Full address
- **Pincode** (Optional): Postal/ZIP code
- **Teaching Classes** (Optional): Comma-separated class IDs or names (e.g., "Class 8, Class 9")

## Notes:

- Column names are case-insensitive and can have variations (e.g., "Name", "name", "NAME" all work)
- Required fields must be filled for each row
- Optional fields can be left empty
- Phone numbers should include country code (e.g., +91 for India)
- Teaching Classes for teachers should be comma-separated
- The system will validate each row and report any errors

## Example Data:

See the sample rows in the CSV files for reference on how to format your data.

