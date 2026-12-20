let bodyStr = "{";
const clickedRow = JSON.parse($("State.clickedRow"));
const formValues = $("[Update Line Item Form].Value");
const columnNames = [
  "total_number_pa",
  "unit_price_override_gbp"
];
const nullableColumns = [
  "unit_price_override_gbp"
];
const updatedRows = [];

for (let columnName of columnNames) {
  let value = formValues[columnName];
  if (value != clickedRow[columnName]) {
    if (nullableColumns.includes(columnName) && (value == null || value == "")) {
      updatedRows.push(`"${columnName}": "-"`);
    } else {
      updatedRows.push(`"${columnName}": "${formValues[columnName]}"`);
    }
  }
}

bodyStr += updatedRows.join(", ");
bodyStr += "}";

return bodyStr;
