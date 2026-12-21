// Creates small original demo PDFs so downloads can be tested end to end.
// Also records their real byte sizes in the demo seed (never fake counts).
import { writeFileSync, readFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const outDir = join(root, 'assets', 'files');
mkdirSync(outDir, { recursive: true });

function makePdf(title, lines) {
  const content = [
    'BT /F1 18 Tf 56 760 Td (' + title.replace(/[()\\]/g, '') + ') Tj ET',
    ...lines.map((line, index) => `BT /F1 11 Tf 56 ${716 - index * 20} Td (${line.replace(/[()\\]/g, '')}) Tj ET`),
  ].join('\n');
  const objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',
    `<< /Length ${content.length} >>\nstream\n${content}\nendstream`,
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  let pdf = '%PDF-1.4\n';
  const offsets = [];
  objects.forEach((object, index) => {
    offsets.push(pdf.length);
    pdf += `${index + 1} 0 obj\n${object}\nendobj\n`;
  });
  const xref = pdf.length;
  pdf += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n`;
  offsets.forEach((offset) => { pdf += `${String(offset).padStart(10, '0')} 00000 n \n`; });
  pdf += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${xref}\n%%EOF\n`;
  return pdf;
}

const files = {
  'study-planner.pdf': ['Weekly Study Planner (Demo)', ['Moner Bondhu - original demo resource.', 'Day / Subject / Goal / Done', '1. Monday', '2. Tuesday', '3. Wednesday', '4. Thursday', '5. Friday', '6. Saturday', '7. Sunday: weekly review (10 minutes)']],
  'focus-checklist.pdf': ['Focused Study Checklist (Demo)', ['1. Phone in another room', '2. One clear goal written down', '3. 25 minute timer', '4. Single subject only', '5. 5 minute break', '6. Recall in your own words', '7. Note what was difficult', '8. Plan the next session', '9. Drink water', '10. Sleep on time']],
  'goal-worksheet.pdf': ['Goal Setting Worksheet (Demo)', ['My goal:', 'Why it matters:', 'Deadline:', 'First step (this week):', 'Second step:', 'Third step:', 'Obstacle and my plan:', 'Who can support me:']],
  'habit-tracker.pdf': ['30 Day Habit Tracker (Demo)', ['Habit:', 'Start date:', 'Days 1-10:  [ ] [ ] [ ] [ ] [ ] [ ] [ ] [ ] [ ] [ ]', 'Days 11-20: [ ] [ ] [ ] [ ] [ ] [ ] [ ] [ ] [ ] [ ]', 'Days 21-30: [ ] [ ] [ ] [ ] [ ] [ ] [ ] [ ] [ ] [ ]', 'Missed a day? Restart the next day.']],
  'morning-checklist.pdf': ['Morning Routine Checklist (Demo)', ['Moner Bondhu - original demo resource.', 'Step 1 (5 min): water, daylight, stretching  [ ]', 'Step 2 (5 min): slow breathing or gratitude  [ ]', 'Step 3 (5 min): write one main goal  [ ]', 'Step 4 (5 min): take the first tiny step  [ ]', 'Today my one main goal is:', 'First tiny step:', 'Missed a day? Restart tomorrow. Consistency means returning.']],
  'weekly-review.pdf': ['Weekly Review Worksheet (Demo)', ['Moner Bondhu - original demo resource.', 'Week ending:', 'Three things I learned:', '1.', '2.', '3.', 'Progress I am proud of:', 'Biggest obstacle and what I will change:', 'Rest and self-care next week:', 'One goal for next week:', 'First step on Monday:']],
};

for (const [name, [title, lines]] of Object.entries(files)) {
  writeFileSync(join(outDir, name), makePdf(title, lines), 'utf8');
}

const seedPath = join(root, 'assets', 'seed', 'content.json');
const seed = JSON.parse(readFileSync(seedPath, 'utf8'));
for (const resource of seed.resources) {
  if (resource.fileName && files[resource.fileName]) {
    resource.fileSizeBytes = readFileSync(join(outDir, resource.fileName)).length;
  }
}
writeFileSync(seedPath, JSON.stringify(seed, null, 2));
console.log('Demo PDFs created and seed updated with real file sizes.');
