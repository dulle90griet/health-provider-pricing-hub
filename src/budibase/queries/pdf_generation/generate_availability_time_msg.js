const seconds = $("[Tender PDF Repeater Block].Rows")[$("[Tender PDF Repeater Block].[Row Index]")].expires_in;
const minutes = seconds / 60;

let message = "_PDFs are available for ";
if (Math.floor(minutes) !== minutes) {
  minutes = Math.floor(minutes);
  seconds = seconds - (minutes * 60);
  message += minutes + " minutes and " + seconds + " seconds";
} else {
  message += minutes + " minutes";
};

message += " after generation.<br />Once opened, click File > Save to retain._"

return message;
