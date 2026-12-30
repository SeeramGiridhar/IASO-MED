import { useState } from 'react';
import { Link } from 'react-router-dom';
import {
    BookOpen,
    CheckCircle2,
    AlertTriangle,
    ArrowRight,
    FileText,
    Scale,
    Tag,
    SlidersHorizontal,
    Stethoscope,
    HelpCircle,
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';

interface SampleMarker {
    test: string;
    category: string;
    value: string;
    unit: string;
    referenceRange: string;
    flag: 'Normal' | 'High' | 'Low';
    explanation: string;
    doctorQuestion: string;
}

const SAMPLE_MARKERS: SampleMarker[] = [
    {
        test: 'Hemoglobin (Hb)',
        category: 'Complete Blood Count (CBC)',
        value: '14.2',
        unit: 'g/dL',
        referenceRange: '13.5 – 17.5 g/dL (Adult Male) / 12.0 – 15.5 g/dL (Adult Female)',
        flag: 'Normal',
        explanation:
            'Measures the oxygen-carrying protein in red blood cells. A value inside the reference interval generally indicates no anemia.',
        doctorQuestion: 'Does my hemoglobin match my age, sex, and energy levels?',
    },
    {
        test: 'Fasting Blood Glucose',
        category: 'Metabolic Panel',
        value: '112',
        unit: 'mg/dL',
        referenceRange: '70 – 99 mg/dL',
        flag: 'High',
        explanation:
            'Flagged "H" (High) because 112 mg/dL sits above the standard fasting baseline (70–99 mg/dL). Readings between 100–125 mg/dL often prompt an HbA1c test to check 3-month blood sugar averages.',
        doctorQuestion: 'Should we order an HbA1c test or repeat fasting glucose?',
    },
    {
        test: 'LDL Cholesterol',
        category: 'Lipid Panel',
        value: '138',
        unit: 'mg/dL',
        referenceRange: '< 100 mg/dL (Optimal)',
        flag: 'High',
        explanation:
            'Often called "bad" cholesterol because excess LDL can accumulate in arterial walls. Doctors evaluate LDL alongside HDL, triglycerides, blood pressure, and family history.',
        doctorQuestion: 'What is my target LDL based on my overall cardiovascular risk?',
    },
    {
        test: 'TSH (Thyroid Stimulating Hormone)',
        category: 'Thyroid Function',
        value: '2.10',
        unit: 'mIU/L',
        referenceRange: '0.40 – 4.00 mIU/L',
        flag: 'Normal',
        explanation:
            'Screens how actively your pituitary gland is signaling your thyroid. A mid-range reading usually suggests balanced thyroid hormone production.',
        doctorQuestion: 'Do I need Free T4 testing if I still have fatigue symptoms?',
    },
    {
        test: 'Vitamin D (25-Hydroxy)',
        category: 'Nutritional Marker',
        value: '18',
        unit: 'ng/mL',
        referenceRange: '30 – 100 ng/mL',
        flag: 'Low',
        explanation:
            'Flagged "L" (Low). Levels under 20 ng/mL are commonly classified as deficient and frequently reviewed for sun exposure or supplementation guidance.',
        doctorQuestion: 'What daily Vitamin D dosage and follow-up timeline do you recommend?',
    },
];

const COMMON_ABBREVIATIONS = [
    { abbr: 'CBC', full: 'Complete Blood Count', desc: 'Evaluates red blood cells, white blood cells, hemoglobin, and platelets.' },
    { abbr: 'CMP / BMP', full: 'Comprehensive / Basic Metabolic Panel', desc: 'Checks blood sugar, electrolytes (sodium, potassium), kidney function, and liver enzymes.' },
    { abbr: 'HbA1c', full: 'Glycated Hemoglobin', desc: 'Estimates your average blood sugar level over the past 2 to 3 months.' },
    { abbr: 'TSH', full: 'Thyroid Stimulating Hormone', desc: 'Primary screening marker for underactive (hypothyroid) or overactive (hyperthyroid) thyroid.' },
    { abbr: 'eGFR', full: 'Estimated Glomerular Filtration Rate', desc: 'Measures how efficiently your kidneys filter waste from your blood.' },
    { abbr: 'ALT / AST', full: 'Liver Transaminases', desc: 'Enzymes checked to assess liver cell health and inflammation.' },
];

export default function LabReportGuidePage() {
    const { isAuthenticated, user } = useAuth();
    const [selectedFlag, setSelectedFlag] = useState<'All' | 'Normal' | 'High' | 'Low'>('All');

    const visibleMarkers =
        selectedFlag === 'All' ? SAMPLE_MARKERS : SAMPLE_MARKERS.filter((m) => m.flag === selectedFlag);

    return (
        <div className="min-h-screen bg-gray-50 py-14">
            <article className="max-w-5xl mx-auto px-4 sm:px-6 lg:px-8 space-y-14">
                {/* Header */}
                <header className="text-center max-w-3xl mx-auto">
                    <div className="inline-flex items-center gap-2 px-4 py-1.5 bg-primary-100 text-primary-800 rounded-full text-sm font-semibold mb-4">
                        <BookOpen className="w-4 h-4" />
                        Patient Health Literacy Guide
                    </div>
                    <h1 className="text-4xl sm:text-5xl font-extrabold text-gray-900 tracking-tight leading-tight">
                        How to Read a Medical Lab Report
                    </h1>
                    <p className="mt-4 text-base sm:text-lg text-gray-600 leading-relaxed">
                        Lab sheets are packed with abbreviations, units, and brackets. Here is a practical breakdown of
                        test units, reference ranges, and flagged values using a sample diagnostic report.
                    </p>
                </header>

                {/* 4 Pillars */}
                <section aria-labelledby="core-parts-heading">
                    <h2 id="core-parts-heading" className="text-2xl font-bold text-gray-900 mb-6">
                        4 Essential Columns on Every Lab Report
                    </h2>
                    <div className="grid sm:grid-cols-2 gap-6">
                        <div className="bg-white rounded-2xl p-6 border border-gray-200 shadow-sm">
                            <div className="w-10 h-10 rounded-xl bg-primary-50 text-primary-700 flex items-center justify-center mb-4">
                                <FileText className="w-5 h-5" />
                            </div>
                            <h3 className="text-lg font-bold text-gray-900 mb-2">1. Test Name (Analyte)</h3>
                            <p className="text-sm text-gray-600 leading-relaxed">
                                Identifies what was measured in your blood, urine, or tissue sample — such as{' '}
                                <strong>Hemoglobin</strong>, <strong>Fasting Glucose</strong>, or <strong>TSH</strong>. Tests are
                                often grouped into panels like a CBC or Lipid Profile.
                            </p>
                        </div>

                        <div className="bg-white rounded-2xl p-6 border border-gray-200 shadow-sm">
                            <div className="w-10 h-10 rounded-xl bg-primary-50 text-primary-700 flex items-center justify-center mb-4">
                                <Scale className="w-5 h-5" />
                            </div>
                            <h3 className="text-lg font-bold text-gray-900 mb-2">2. Result Value &amp; Units</h3>
                            <p className="text-sm text-gray-600 leading-relaxed">
                                Numbers without units can mislead. Common lab units include <strong>mg/dL</strong> (milligrams per
                                deciliter), <strong>g/dL</strong>, <strong>mmol/L</strong> (common outside the US/India), and{' '}
                                <strong>mIU/L</strong>. Always compare results using matching units.
                            </p>
                        </div>

                        <div className="bg-white rounded-2xl p-6 border border-gray-200 shadow-sm">
                            <div className="w-10 h-10 rounded-xl bg-primary-50 text-primary-700 flex items-center justify-center mb-4">
                                <SlidersHorizontal className="w-5 h-5" />
                            </div>
                            <h3 className="text-lg font-bold text-gray-900 mb-2">3. Reference Range</h3>
                            <p className="text-sm text-gray-600 leading-relaxed">
                                Also called the &quot;normal range,&quot; this interval covers roughly 95% of healthy individuals tested
                                by that laboratory. Ranges vary slightly by <strong>lab equipment, age, sex, and pregnancy status</strong>.
                            </p>
                        </div>

                        <div className="bg-white rounded-2xl p-6 border border-gray-200 shadow-sm">
                            <div className="w-10 h-10 rounded-xl bg-amber-50 text-amber-700 flex items-center justify-center mb-4">
                                <Tag className="w-5 h-5" />
                            </div>
                            <h3 className="text-lg font-bold text-gray-900 mb-2">4. Flagged Values (H / L / Critical)</h3>
                            <p className="text-sm text-gray-600 leading-relaxed">
                                Labs mark results outside the reference interval with <strong>H</strong> (High),{' '}
                                <strong>L</strong> (Low), or bold text. Slightly flagged numbers can happen from dehydration, recent
                                meals, or stress — always review them in full clinical context.
                            </p>
                        </div>
                    </div>
                </section>

                {/* Sample Lab Report Table */}
                <section aria-labelledby="sample-report-heading" className="bg-white rounded-3xl p-6 sm:p-8 border border-gray-200 shadow-sm">
                    <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-6 pb-5 border-b border-gray-100">
                        <div>
                            <h2 id="sample-report-heading" className="text-2xl font-bold text-gray-900">
                                Sample Lab Report Walkthrough
                            </h2>
                            <p className="text-sm text-gray-600 mt-1">
                                Filter the sample results below to see how units, ranges, and High/Low flags are interpreted.
                            </p>
                        </div>
                        <div className="flex flex-wrap gap-2" role="group" aria-label="Filter sample lab markers by flag status">
                            {(['All', 'Normal', 'High', 'Low'] as const).map((flag) => (
                                <button
                                    key={flag}
                                    type="button"
                                    onClick={() => setSelectedFlag(flag)}
                                    className={`px-3.5 py-1.5 rounded-xl text-xs font-bold border transition-colors ${
                                        selectedFlag === flag
                                            ? 'bg-primary-600 text-white border-primary-600'
                                            : 'bg-gray-50 text-gray-700 border-gray-200 hover:border-primary-300'
                                    }`}
                                >
                                    {flag}
                                </button>
                            ))}
                        </div>
                    </div>

                    <div className="space-y-4">
                        {visibleMarkers.map((marker) => {
                            const badgeClass =
                                marker.flag === 'Normal'
                                    ? 'bg-green-50 text-green-800 border-green-200'
                                    : marker.flag === 'High'
                                    ? 'bg-amber-50 text-amber-900 border-amber-200'
                                    : 'bg-blue-50 text-blue-900 border-blue-200';

                            return (
                                <div key={marker.test} className="p-5 rounded-2xl bg-gray-50/80 border border-gray-200/80 space-y-3">
                                    <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                                        <div>
                                            <span className="text-[11px] font-bold uppercase tracking-wider text-primary-700">
                                                {marker.category}
                                            </span>
                                            <h3 className="text-lg font-bold text-gray-900">{marker.test}</h3>
                                        </div>
                                        <div className="flex items-center gap-3">
                                            <div className="text-right">
                                                <p className="text-xl font-extrabold text-gray-900">
                                                    {marker.value}{' '}
                                                    <span className="text-xs font-semibold text-gray-600">{marker.unit}</span>
                                                </p>
                                                <p className="text-xs text-gray-600">Ref: {marker.referenceRange}</p>
                                            </div>
                                            <span className={`inline-flex items-center gap-1 px-3 py-1 rounded-full text-xs font-bold border ${badgeClass}`}>
                                                {marker.flag === 'Normal' ? (
                                                    <CheckCircle2 className="w-3.5 h-3.5" />
                                                ) : (
                                                    <AlertTriangle className="w-3.5 h-3.5" />
                                                )}
                                                {marker.flag}
                                            </span>
                                        </div>
                                    </div>

                                    <p className="text-sm text-gray-700 leading-relaxed">{marker.explanation}</p>

                                    <div className="pt-2 border-t border-gray-200/70 flex items-start gap-2 text-xs text-gray-700">
                                        <Stethoscope className="w-4 h-4 text-primary-700 shrink-0 mt-0.5" />
                                        <span>
                                            <strong>Question for your doctor:</strong> {marker.doctorQuestion}
                                        </span>
                                    </div>
                                </div>
                            );
                        })}
                    </div>
                </section>

                {/* Common Abbreviations */}
                <section aria-labelledby="abbr-heading">
                    <h2 id="abbr-heading" className="text-2xl font-bold text-gray-900 mb-6">
                        Common Lab Abbreviations Explained
                    </h2>
                    <div className="grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
                        {COMMON_ABBREVIATIONS.map((item) => (
                            <div key={item.abbr} className="bg-white rounded-2xl p-5 border border-gray-200 shadow-sm">
                                <p className="text-sm font-extrabold text-primary-700">{item.abbr}</p>
                                <p className="text-xs font-bold text-gray-900 mt-0.5">{item.full}</p>
                                <p className="text-xs text-gray-600 mt-2 leading-relaxed">{item.desc}</p>
                            </div>
                        ))}
                    </div>
                </section>

                {/* Medical Disclaimer & CTA */}
                <section className="bg-gradient-to-br from-gray-900 to-gray-800 rounded-3xl p-8 sm:p-10 text-white">
                    <div className="max-w-3xl space-y-4">
                        <div className="inline-flex items-center gap-2 px-3 py-1 bg-white/10 rounded-full text-xs font-semibold text-primary-300">
                            <HelpCircle className="w-3.5 h-3.5" />
                            Educational Resource Only
                        </div>
                        <h2 className="text-2xl sm:text-3xl font-bold">Want an Instant Breakdown of Your Own Report?</h2>
                        <p className="text-sm text-gray-300 leading-relaxed">
                            Upload a blood panel, lipid profile, or thyroid report to IASO Med to extract your biomarkers, view
                            reference comparisons, and prepare clearer questions for your physician. AI summaries do not replace
                            professional medical advice or diagnosis.
                        </p>
                        <div className="pt-2 flex flex-col sm:flex-row gap-3">
                            <Link
                                to={isAuthenticated && user?.role === 'patient' ? '/patient/upload' : '/register'}
                                className="inline-flex items-center justify-center gap-2 px-6 py-3.5 bg-primary-600 hover:bg-primary-500 text-white text-sm font-bold rounded-2xl transition-colors"
                            >
                                {isAuthenticated && user?.role === 'patient' ? 'Upload Your Lab Report' : 'Analyze Your Report Free'}
                                <ArrowRight className="w-4 h-4" />
                            </Link>
                            <Link
                                to="/help"
                                className="inline-flex items-center justify-center gap-2 px-6 py-3.5 bg-white/10 hover:bg-white/20 text-white text-sm font-bold rounded-2xl transition-colors"
                            >
                                Visit Help Center
                            </Link>
                        </div>
                    </div>
                </section>
            </article>
        </div>
    );
}
