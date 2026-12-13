import { useState } from 'react';
import { Download, Printer, FileJson, Loader2, AlertCircle } from 'lucide-react';
import { supabase } from '../../lib/supabase';

interface MedicalDataExportCardProps {
    userId: string;
    profile: {
        name: string;
        email: string;
        phone: string;
        dob: string;
        gender: string;
        bloodGroup: string;
        allergies: string[];
        medicalHistory: string;
        emergencyContact: { name?: string; phone?: string } | null;
    };
}

function escapeHtml(text: unknown): string {
    return String(text ?? '')
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;');
}

export default function MedicalDataExportCard({ userId, profile }: MedicalDataExportCardProps) {
    const [exportingMode, setExportingMode] = useState<'json' | 'print' | null>(null);
    const [error, setError] = useState<string | null>(null);

    const fetchExportBundle = async () => {
        const [{ data: reports, error: reportsErr }, { data: appointments, error: apptErr }] = await Promise.all([
            supabase
                .from('reports')
                .select('id, title, category, report_type, hospital_clinic, report_date, status, ai_summary, ai_analysis, patient_notes, created_at')
                .eq('patient_id', userId)
                .order('report_date', { ascending: false }),
            supabase
                .from('appointments')
                .select('id, appointment_date, reason, status, created_at')
                .eq('patient_id', userId)
                .order('appointment_date', { ascending: false }),
        ]);

        if (reportsErr) throw reportsErr;
        if (apptErr) throw apptErr;

        return {
            exportedAt: new Date().toISOString(),
            platform: 'IASO Med',
            patientProfile: profile,
            reports: reports || [],
            appointments: appointments || [],
        };
    };

    const handleDownloadJson = async () => {
        setExportingMode('json');
        setError(null);
        try {
            const bundle = await fetchExportBundle();
            const blob = new Blob([JSON.stringify(bundle, null, 2)], { type: 'application/json' });
            const url = URL.createObjectURL(blob);
            const anchor = document.createElement('a');
            anchor.href = url;
            anchor.download = `iaso-med-health-data-${new Date().toISOString().split('T')[0]}.json`;
            document.body.appendChild(anchor);
            anchor.click();
            anchor.remove();
            URL.revokeObjectURL(url);
        } catch (err: unknown) {
            setError(err instanceof Error ? err.message : 'Unable to export health data.');
        } finally {
            setExportingMode(null);
        }
    };

    const handlePrintSummary = async () => {
        setExportingMode('print');
        setError(null);
        try {
            const bundle = await fetchExportBundle();
            const reportsHtml = bundle.reports.length
                ? bundle.reports
                    .map(
                        (r) => `
                        <div style="border:1px solid #e5e7eb;border-radius:10px;padding:12px;margin-bottom:10px;">
                            <div style="font-weight:700;font-size:14px;">${escapeHtml(r.title)} (${escapeHtml(r.status || 'pending')})</div>
                            <div style="font-size:12px;color:#6b7280;margin:4px 0;">Date: ${escapeHtml(r.report_date)} • ${escapeHtml(r.hospital_clinic || 'Lab Report')}</div>
                            ${r.ai_summary ? `<p style="font-size:13px;margin:6px 0 0;">${escapeHtml(r.ai_summary)}</p>` : ''}
                        </div>`,
                    )
                    .join('')
                : '<p style="color:#6b7280;font-size:13px;">No reports uploaded yet.</p>';

            const html = `<!doctype html>
<html>
<head>
<meta charset="utf-8" />
<title>IASO Med - Personal Health Summary</title>
<style>
  body { font-family: system-ui, -apple-system, sans-serif; color: #111827; max-width: 780px; margin: 32px auto; padding: 0 20px; line-height: 1.5; }
  h1 { color: #0f766e; margin-bottom: 4px; }
  h2 { font-size: 16px; border-bottom: 1px solid #e5e7eb; padding-bottom: 6px; margin-top: 24px; }
  .grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 10px; font-size: 13px; }
  .box { background: #f9fafb; border: 1px solid #e5e7eb; border-radius: 8px; padding: 10px; }
</style>
</head>
<body>
  <h1>IASO Med — Health Data Summary</h1>
  <p style="font-size:12px;color:#6b7280;">Exported on ${escapeHtml(new Date().toLocaleString())}</p>
  <h2>Personal &amp; Health Profile</h2>
  <div class="grid">
    <div class="box"><strong>Name:</strong> ${escapeHtml(profile.name)}</div>
    <div class="box"><strong>Email:</strong> ${escapeHtml(profile.email)}</div>
    <div class="box"><strong>Phone:</strong> ${escapeHtml(profile.phone || 'Not provided')}</div>
    <div class="box"><strong>Date of Birth:</strong> ${escapeHtml(profile.dob)}</div>
    <div class="box"><strong>Gender:</strong> ${escapeHtml(profile.gender)}</div>
    <div class="box"><strong>Blood Group:</strong> ${escapeHtml(profile.bloodGroup)}</div>
  </div>
  <p style="font-size:13px;margin-top:12px;"><strong>Allergies:</strong> ${escapeHtml(profile.allergies.length ? profile.allergies.join(', ') : 'None recorded')}</p>
  <p style="font-size:13px;"><strong>Medical History:</strong> ${escapeHtml(profile.medicalHistory || 'None recorded')}</p>
  <h2>Medical Reports (${bundle.reports.length})</h2>
  ${reportsHtml}
  <h2>Appointments (${bundle.appointments.length})</h2>
  <p style="font-size:13px;color:#4b5563;">Total booked appointments: ${bundle.appointments.length}</p>
</body>
</html>`;

            const win = window.open('', '_blank');
            if (!win) {
                setError('Pop-up blocked. Please allow pop-ups or use Download JSON instead.');
                return;
            }
            win.document.open();
            win.document.write(html);
            win.document.close();
            win.focus();
            win.print();
        } catch (err: unknown) {
            setError(err instanceof Error ? err.message : 'Unable to generate printable summary.');
        } finally {
            setExportingMode(null);
        }
    };

    return (
        <section className="bg-white rounded-3xl border border-gray-100 p-8 shadow-sm">
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                <div className="flex items-start gap-3">
                    <div className="w-10 h-10 rounded-xl bg-indigo-50 flex items-center justify-center text-indigo-600 shrink-0">
                        <Download className="w-5 h-5" />
                    </div>
                    <div>
                        <h3 className="text-xl font-bold text-gray-900">Download My Medical Data</h3>
                        <p className="text-xs text-gray-500 mt-0.5">
                            Export your health profile, report summaries, and appointment history anytime.
                        </p>
                    </div>
                </div>

                <div className="flex flex-wrap gap-2.5 shrink-0">
                    <button
                        type="button"
                        onClick={handleDownloadJson}
                        disabled={!!exportingMode}
                        className="inline-flex items-center gap-2 px-4 py-2.5 bg-gray-900 hover:bg-primary-600 text-white text-xs font-bold rounded-xl transition-colors disabled:opacity-60"
                    >
                        {exportingMode === 'json' ? <Loader2 className="w-4 h-4 animate-spin" /> : <FileJson className="w-4 h-4" />}
                        Download JSON
                    </button>
                    <button
                        type="button"
                        onClick={handlePrintSummary}
                        disabled={!!exportingMode}
                        className="inline-flex items-center gap-2 px-4 py-2.5 bg-gray-100 hover:bg-gray-200 text-gray-800 text-xs font-bold rounded-xl transition-colors disabled:opacity-60"
                    >
                        {exportingMode === 'print' ? <Loader2 className="w-4 h-4 animate-spin" /> : <Printer className="w-4 h-4" />}
                        Print / Save PDF
                    </button>
                </div>
            </div>

            {error && (
                <div className="mt-4 p-3.5 bg-red-50 border border-red-100 rounded-xl flex items-start gap-2.5 text-red-600 text-xs font-medium">
                    <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
                    <p>{error}</p>
                </div>
            )}
        </section>
    );
}
