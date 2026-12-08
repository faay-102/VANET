// Client-side CSV download and clean printable PDF report generator (zero external dependencies)

export function downloadCsv(filename: string, headers: string[], rows: Array<Array<string | number | boolean | null | undefined>>): void {
  const escapeCell = (val: unknown): string => {
    const str = val === null || val === undefined ? '' : String(val);
    if (/[",\n\r]/.test(str)) {
      return `"${str.replace(/"/g, '""')}"`;
    }
    return str;
  };
  const lines = [
    headers.map(escapeCell).join(','),
    ...rows.map((r) => r.map(escapeCell).join(',')),
  ];
  const blob = new Blob([lines.join('\r\n')], { type: 'text/csv;charset=utf-8;' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  URL.revokeObjectURL(url);
}

export function printHtmlReport(title: string, subtitle: string, sectionsHtml: string): void {
  const win = window.open('', '_blank', 'width=960,height=720');
  if (!win) return;
  win.document.write(`<!doctype html>
<html>
<head>
  <meta charset="utf-8" />
  <title>${title}</title>
  <style>
    body { font-family: Inter, Segoe UI, Arial, sans-serif; color: #0f172a; margin: 32px; line-height: 1.5; }
    .hdr { border-bottom: 3px solid #f97316; padding-bottom: 12px; margin-bottom: 20px; display: flex; justify-content: space-between; align-items: flex-end; }
    h1 { margin: 0; font-size: 20px; color: #0f172a; }
    .sub { font-size: 12px; color: #64748b; margin-top: 4px; }
    .meta { font-size: 11px; color: #475569; text-align: right; }
    h2 { font-size: 14px; color: #ea580c; margin: 18px 0 8px; text-transform: uppercase; letter-spacing: 0.04em; }
    table { width: 100%; border-collapse: collapse; font-size: 11px; margin-bottom: 16px; }
    th, td { border: 1px solid #cbd5e1; padding: 6px 8px; text-align: left; }
    th { background: #f8fafc; font-weight: 700; }
    .box { background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 12px; font-size: 12px; margin-bottom: 14px; }
    @media print { body { margin: 16px; } }
  </style>
</head>
<body>
  <div class="hdr">
    <div>
      <h1>TRAFFIX — ${title}</h1>
      <div class="sub">${subtitle}</div>
    </div>
    <div class="meta">Generated: ${new Date().toLocaleString()}<br/>VANET Cybersecurity &amp; Traffic Intelligence</div>
  </div>
  ${sectionsHtml}
  <script>window.onload = function(){ window.print(); };</script>
</body>
</html>`);
  win.document.close();
}
