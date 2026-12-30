import { useState, useEffect, useCallback, useMemo } from 'react';
import { Link } from 'react-router-dom';
import {
    TrendingUp,
    TrendingDown,
    Minus,
    Upload,
    AlertCircle,
    Loader2,
    Calendar,
    Activity,
    FileText,
} from 'lucide-react';
import { supabase } from '../../lib/supabase';
import { useAuth } from '../../context/AuthContext';

interface MarkerEntry {
    name?: string;
    value?: string | number;
    unit?: string;
    range?: string;
    status?: string;
}

interface ReportTrendRow {
    id: string;
    title: string;
    report_date: string;
    status: string;
    ai_analysis?: {
        markers?: MarkerEntry[];
    } | null;
}

interface TrendPoint {
    reportId: string;
    reportTitle: string;
    date: string;
    numericValue: number;
    rawValue: string;
    unit: string;
    range: string;
    status: 'normal' | 'warning' | 'critical';
}

function parseNumericValue(val: string | number | undefined): number | null {
    if (typeof val === 'number') return Number.isFinite(val) ? val : null;
    if (!val) return null;
    const match = String(val).replace(/,/g, '').match(/-?\d+(\.\d+)?/);
    if (!match) return null;
    const parsed = parseFloat(match[0]);
    return Number.isFinite(parsed) ? parsed : null;
}

export default function HealthTrendsPage() {
    const { user } = useAuth();
    const [reports, setReports] = useState<ReportTrendRow[]>([]);
    const [isLoading, setIsLoading] = useState(true);
    const [error, setError] = useState<string | null>(null);
    const [selectedMarker, setSelectedMarker] = useState<string>('');
    const [activeIndex, setActiveIndex] = useState<number | null>(null);

    const fetchReportsForTrends = useCallback(async () => {
        if (!user) return;
        setIsLoading(true);
        setError(null);
        try {
            const { data, error: fetchErr } = await supabase
                .from('reports')
                .select('id, title, report_date, status, ai_analysis')
                .eq('patient_id', user.id)
                .order('report_date', { ascending: true });

            if (fetchErr) throw fetchErr;
            setReports((data || []) as ReportTrendRow[]);
        } catch (err: unknown) {
            const msg = err instanceof Error ? err.message : 'Failed to load health trends.';
            setError(msg);
        } finally {
            setIsLoading(false);
        }
    }, [user]);

    useEffect(() => {
        fetchReportsForTrends();
    }, [fetchReportsForTrends]);

    const markerSeriesMap = useMemo(() => {
        const map = new Map<string, { label: string; points: TrendPoint[] }>();

        for (const r of reports) {
            const markers = r.ai_analysis?.markers;
            if (!Array.isArray(markers)) continue;

            for (const m of markers) {
                const rawName = (m.name || '').trim();
                const num = parseNumericValue(m.value);
                if (!rawName || num === null) continue;

                const key = rawName.toLowerCase();
                if (!map.has(key)) {
                    map.set(key, { label: rawName, points: [] });
                }
                const statusLower = (m.status || 'normal').toLowerCase();
                const status: TrendPoint['status'] =
                    statusLower === 'critical' ? 'critical' : statusLower === 'warning' ? 'warning' : 'normal';

                map.get(key)!.points.push({
                    reportId: r.id,
                    reportTitle: r.title,
                    date: r.report_date,
                    numericValue: num,
                    rawValue: String(m.value ?? num),
                    unit: m.unit || '',
                    range: m.range || 'Not specified',
                    status,
                });
            }
        }

        // Prefer markers with >= 2 readings first, then alphabetical
        return Array.from(map.entries()).sort((a, b) => b[1].points.length - a[1].points.length);
    }, [reports]);

    const activeMarkerKey = useMemo(() => {
        if (selectedMarker && markerSeriesMap.some(([k]) => k === selectedMarker)) {
            return selectedMarker;
        }
        return markerSeriesMap[0]?.[0] || '';
    }, [selectedMarker, markerSeriesMap]);

    const activeSeries = markerSeriesMap.find(([k]) => k === activeMarkerKey)?.[1] || null;

    // SVG chart geometry
    const chartData = useMemo(() => {
        if (!activeSeries || activeSeries.points.length === 0) return null;
        const pts = activeSeries.points;
        const width = 720;
        const height = 260;
        const padX = 54;
        const padY = 34;

        const values = pts.map((p) => p.numericValue);
        const rawMin = Math.min(...values);
        const rawMax = Math.max(...values);
        const span = rawMax - rawMin || Math.max(Math.abs(rawMax) * 0.2, 1);
        const minVal = rawMin - span * 0.15;
        const maxVal = rawMax + span * 0.15;

        const coords = pts.map((p, idx) => {
            const x = pts.length === 1 ? width / 2 : padX + (idx / (pts.length - 1)) * (width - padX * 2);
            const y = height - padY - ((p.numericValue - minVal) / (maxVal - minVal)) * (height - padY * 2);
            return { x, y, point: p };
        });

        const polyline = coords.map((c) => `${c.x.toFixed(1)},${c.y.toFixed(1)}`).join(' ');
        const areaPath =
            coords.length > 1
                ? `M ${coords[0].x.toFixed(1)},${(height - padY).toFixed(1)} ` +
                  coords.map((c) => `L ${c.x.toFixed(1)},${c.y.toFixed(1)}`).join(' ') +
                  ` L ${coords[coords.length - 1].x.toFixed(1)},${(height - padY).toFixed(1)} Z`
                : '';

        return { width, height, padX, padY, minVal, maxVal, coords, polyline, areaPath };
    }, [activeSeries]);

    const deltaSummary = useMemo(() => {
        if (!activeSeries || activeSeries.points.length < 2) return null;
        const first = activeSeries.points[0];
        const latest = activeSeries.points[activeSeries.points.length - 1];
        const diff = latest.numericValue - first.numericValue;
        const pct = first.numericValue !== 0 ? (diff / first.numericValue) * 100 : 0;
        return { diff, pct, latest, unit: latest.unit };
    }, [activeSeries]);

    return (
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8 font-outfit">
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-8">
                <div>
                    <h1 className="text-2xl lg:text-3xl font-bold text-gray-900 tracking-tight">Health Trend Tracking</h1>
                    <p className="text-gray-500 text-sm mt-1">
                        Monitor how your extracted lab biomarkers change across sequential reports over time.
                    </p>
                </div>
                <Link
                    to="/patient/upload"
                    className="self-start sm:self-auto inline-flex items-center gap-2 px-5 py-2.5 bg-primary-600 text-white font-semibold rounded-xl hover:bg-primary-700 shadow-lg shadow-primary-500/20 transition-all text-sm"
                >
                    <Upload className="w-4 h-4" />
                    Upload Report
                </Link>
            </div>

            {error && (
                <div className="mb-6 p-4 bg-red-50 border border-red-100 rounded-2xl flex items-center gap-3 text-red-700 text-sm font-medium">
                    <AlertCircle className="w-5 h-5 shrink-0" />
                    <p>{error}</p>
                </div>
            )}

            {isLoading ? (
                <div className="py-24 flex flex-col items-center justify-center bg-white rounded-3xl border border-gray-100">
                    <Loader2 className="w-9 h-9 text-primary-600 animate-spin mb-3" />
                    <p className="text-sm text-gray-500 font-medium">Analyzing biomarker history...</p>
                </div>
            ) : markerSeriesMap.length === 0 ? (
                <div className="py-20 px-6 text-center bg-white rounded-3xl border border-gray-100 shadow-sm">
                    <div className="w-16 h-16 bg-primary-50 rounded-2xl flex items-center justify-center mx-auto mb-5 text-primary-600">
                        <Activity className="w-8 h-8" />
                    </div>
                    <h2 className="text-xl font-bold text-gray-900">No Biomarker Trends Yet</h2>
                    <p className="text-sm text-gray-500 max-w-md mx-auto mt-2 leading-relaxed">
                        Upload and analyze at least one medical lab report with extracted markers (like Hemoglobin, Glucose, or
                        Cholesterol) to visualize your trends over time.
                    </p>
                    <Link
                        to="/patient/upload"
                        className="mt-6 inline-flex items-center gap-2 px-6 py-3 bg-primary-600 hover:bg-primary-700 text-white font-bold rounded-xl transition-colors text-sm"
                    >
                        <Upload className="w-4 h-4" />
                        Upload First Report
                    </Link>
                </div>
            ) : (
                <div className="space-y-8">
                    {/* Biomarker Selector Pills */}
                    <div className="bg-white rounded-3xl border border-gray-200 p-5 shadow-sm">
                        <p className="text-xs font-bold uppercase tracking-wider text-gray-500 mb-3">
                            Select Biomarker ({markerSeriesMap.length} detected)
                        </p>
                        <div className="flex flex-wrap gap-2">
                            {markerSeriesMap.map(([key, series]) => (
                                <button
                                    key={key}
                                    type="button"
                                    onClick={() => {
                                        setSelectedMarker(key);
                                        setActiveIndex(null);
                                    }}
                                    className={`px-4 py-2 rounded-xl text-xs font-bold border transition-all flex items-center gap-2 ${
                                        activeMarkerKey === key
                                            ? 'bg-primary-600 text-white border-primary-600 shadow-md shadow-primary-500/20'
                                            : 'bg-gray-50 text-gray-700 border-gray-200 hover:border-primary-300'
                                    }`}
                                >
                                    <span>{series.label}</span>
                                    <span
                                        className={`px-1.5 py-0.5 rounded text-[10px] ${
                                            activeMarkerKey === key ? 'bg-white/20 text-white' : 'bg-gray-200 text-gray-600'
                                        }`}
                                    >
                                        {series.points.length}
                                    </span>
                                </button>
                            ))}
                        </div>
                    </div>

                    {activeSeries && chartData && (
                        <>
                            {/* Chart Card */}
                            <div className="bg-white rounded-3xl border border-gray-200 p-6 sm:p-8 shadow-sm">
                                <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-6 pb-4 border-b border-gray-100">
                                    <div>
                                        <h2 className="text-xl font-bold text-gray-900">{activeSeries.label}</h2>
                                        <p className="text-xs text-gray-500 mt-0.5">
                                            {activeSeries.points.length}{' '}
                                            {activeSeries.points.length === 1 ? 'reading recorded' : 'readings over time'}
                                            {activeSeries.points[0].unit ? ` • Unit: ${activeSeries.points[0].unit}` : ''}
                                        </p>
                                    </div>

                                    {deltaSummary ? (
                                        <div
                                            className={`inline-flex items-center gap-2 px-4 py-2 rounded-2xl text-xs font-bold border ${
                                                Math.abs(deltaSummary.pct) < 1
                                                    ? 'bg-gray-50 text-gray-700 border-gray-200'
                                                    : deltaSummary.diff > 0
                                                    ? 'bg-amber-50 text-amber-800 border-amber-200'
                                                    : 'bg-green-50 text-green-800 border-green-200'
                                            }`}
                                        >
                                            {deltaSummary.diff > 0 ? (
                                                <TrendingUp className="w-4 h-4" />
                                            ) : deltaSummary.diff < 0 ? (
                                                <TrendingDown className="w-4 h-4" />
                                            ) : (
                                                <Minus className="w-4 h-4" />
                                            )}
                                            <span>
                                                {deltaSummary.diff >= 0 ? '+' : ''}
                                                {deltaSummary.diff.toFixed(2)} {deltaSummary.unit} (
                                                {deltaSummary.pct >= 0 ? '+' : ''}
                                                {deltaSummary.pct.toFixed(1)}% vs earliest)
                                            </span>
                                        </div>
                                    ) : (
                                        <span className="text-xs font-semibold text-gray-500 bg-gray-50 px-3 py-1.5 rounded-xl border border-gray-200">
                                            Upload a second report to see change %
                                        </span>
                                    )}
                                </div>

                                {/* Responsive SVG Line Chart */}
                                <div className="w-full overflow-x-auto">
                                    <svg
                                        viewBox={`0 0 ${chartData.width} ${chartData.height}`}
                                        className="w-full min-w-[460px] h-64"
                                        role="img"
                                        aria-label={`${activeSeries.label} trend chart`}
                                    >
                                        <defs>
                                            <linearGradient id="iasoTrendFill" x1="0" y1="0" x2="0" y2="1">
                                                <stop offset="0%" stopColor="#0d9488" stopOpacity="0.22" />
                                                <stop offset="100%" stopColor="#0d9488" stopOpacity="0.01" />
                                            </linearGradient>
                                        </defs>

                                        {/* Horizontal Guide Lines */}
                                        {[0, 0.5, 1].map((t) => {
                                            const y =
                                                chartData.height -
                                                chartData.padY -
                                                t * (chartData.height - chartData.padY * 2);
                                            const labelVal = chartData.minVal + t * (chartData.maxVal - chartData.minVal);
                                            return (
                                                <g key={t}>
                                                    <line
                                                        x1={chartData.padX}
                                                        y1={y}
                                                        x2={chartData.width - chartData.padX}
                                                        y2={y}
                                                        stroke="#e5e7eb"
                                                        strokeDasharray="4 4"
                                                    />
                                                    <text
                                                        x={chartData.padX - 8}
                                                        y={y + 4}
                                                        textAnchor="end"
                                                        className="fill-gray-500 text-[11px] font-semibold"
                                                    >
                                                        {labelVal.toFixed(1)}
                                                    </text>
                                                </g>
                                            );
                                        })}

                                        {/* Area Fill */}
                                        {chartData.areaPath && (
                                            <path d={chartData.areaPath} fill="url(#iasoTrendFill)" />
                                        )}

                                        {/* Line Path */}
                                        {chartData.coords.length > 1 && (
                                            <polyline
                                                fill="none"
                                                stroke="#0d9488"
                                                strokeWidth="3"
                                                strokeLinecap="round"
                                                strokeLinejoin="round"
                                                points={chartData.polyline}
                                            />
                                        )}

                                        {/* Data Points */}
                                        {chartData.coords.map((c, idx) => {
                                            const color =
                                                c.point.status === 'critical'
                                                    ? '#dc2626'
                                                    : c.point.status === 'warning'
                                                    ? '#d97706'
                                                    : '#0d9488';
                                            const isSelected = activeIndex === idx;
                                            return (
                                                <g
                                                    key={`${c.point.reportId}-${idx}`}
                                                    className="cursor-pointer"
                                                    onClick={() => setActiveIndex(idx)}
                                                >
                                                    <circle
                                                        cx={c.x}
                                                        cy={c.y}
                                                        r={isSelected ? 8 : 6}
                                                        fill="#ffffff"
                                                        stroke={color}
                                                        strokeWidth="3"
                                                    />
                                                    <text
                                                        x={c.x}
                                                        y={c.y - 12}
                                                        textAnchor="middle"
                                                        className="fill-gray-800 text-[11px] font-bold"
                                                    >
                                                        {c.point.numericValue}
                                                    </text>
                                                    <text
                                                        x={c.x}
                                                        y={chartData.height - 8}
                                                        textAnchor="middle"
                                                        className="fill-gray-500 text-[10px] font-medium"
                                                    >
                                                        {new Date(c.point.date).toLocaleDateString(undefined, {
                                                            month: 'short',
                                                            day: 'numeric',
                                                        })}
                                                    </text>
                                                </g>
                                            );
                                        })}
                                    </svg>
                                </div>
                            </div>

                            {/* Chronological Table */}
                            <div className="bg-white rounded-3xl border border-gray-200 overflow-hidden shadow-sm">
                                <div className="px-6 py-4 bg-gray-50 border-b border-gray-100">
                                    <h3 className="text-sm font-bold text-gray-900">Recorded Measurements</h3>
                                </div>
                                <div className="divide-y divide-gray-100">
                                    {[...activeSeries.points].reverse().map((pt, idx) => (
                                        <div
                                            key={`${pt.reportId}-${idx}`}
                                            className="p-5 flex flex-col sm:flex-row sm:items-center justify-between gap-4 hover:bg-gray-50/70 transition-colors"
                                        >
                                            <div className="flex items-start gap-3">
                                                <div className="w-10 h-10 rounded-xl bg-primary-50 text-primary-600 flex items-center justify-center shrink-0">
                                                    <FileText className="w-5 h-5" />
                                                </div>
                                                <div>
                                                    <Link
                                                        to={`/patient/reports/${pt.reportId}`}
                                                        className="text-sm font-bold text-gray-900 hover:text-primary-600 hover:underline"
                                                    >
                                                        {pt.reportTitle}
                                                    </Link>
                                                    <p className="text-xs text-gray-500 flex items-center gap-1.5 mt-0.5">
                                                        <Calendar className="w-3.5 h-3.5" />
                                                        {new Date(pt.date).toLocaleDateString()} &bull; Reference: {pt.range}
                                                    </p>
                                                </div>
                                            </div>
                                            <div className="flex items-center gap-3 self-end sm:self-auto">
                                                <span className="text-lg font-extrabold text-gray-900">
                                                    {pt.rawValue} <span className="text-xs font-normal text-gray-500">{pt.unit}</span>
                                                </span>
                                                <span
                                                    className={`px-3 py-1 rounded-full text-xs font-bold uppercase ${
                                                        pt.status === 'critical'
                                                            ? 'bg-red-50 text-red-700'
                                                            : pt.status === 'warning'
                                                            ? 'bg-amber-50 text-amber-800'
                                                            : 'bg-green-50 text-green-700'
                                                    }`}
                                                >
                                                    {pt.status}
                                                </span>
                                            </div>
                                        </div>
                                    ))}
                                </div>
                            </div>
                        </>
                    )}
                </div>
            )}
        </div>
    );
}
