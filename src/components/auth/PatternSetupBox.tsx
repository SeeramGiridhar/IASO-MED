import { useState } from 'react';
import { AlertCircle, CheckCircle2, Loader2 } from 'lucide-react';
import PatternGrid from './PatternGrid';
import { hashPattern, MIN_PATTERN_NODES, patternsMatch, setSessionPatternUnlocked } from '../../lib/patternLock';
import { supabase } from '../../lib/supabase';

interface PatternSetupBoxProps {
    userId: string;
    onSuccess: () => void | Promise<void>;
    onCancel?: () => void;
    cancelLabel?: string;
}

export default function PatternSetupBox({
    userId,
    onSuccess,
    onCancel,
    cancelLabel = 'Cancel',
}: PatternSetupBoxProps) {
    const [stage, setStage] = useState<'draw' | 'confirm'>('draw');
    const [firstPattern, setFirstPattern] = useState<number[] | null>(null);
    const [gridStatus, setGridStatus] = useState<'idle' | 'error' | 'success'>('idle');
    const [isSaving, setIsSaving] = useState(false);
    const [message, setMessage] = useState<string | null>(null);

    const handlePatternDrawn = async (nodes: number[]) => {
        setMessage(null);

        if (stage === 'draw') {
            setFirstPattern(nodes);
            setGridStatus('success');
            setTimeout(() => {
                setGridStatus('idle');
                setStage('confirm');
            }, 250);
            return;
        }

        if (!firstPattern || !patternsMatch(firstPattern, nodes)) {
            setGridStatus('error');
            setMessage('Patterns did not match. Draw your new pattern again.');
            setFirstPattern(null);
            setStage('draw');
            setTimeout(() => setGridStatus('idle'), 700);
            return;
        }

        setIsSaving(true);
        try {
            const patternHash = await hashPattern(userId, nodes);
            const { error } = await supabase.rpc('set_security_pattern', { p_hash: patternHash });
            if (error) throw error;

            setSessionPatternUnlocked(userId, true);
            setGridStatus('success');
            await onSuccess();
        } catch (err: unknown) {
            setGridStatus('error');
            setMessage(err instanceof Error ? err.message : 'Unable to save security pattern.');
            setFirstPattern(null);
            setStage('draw');
        } finally {
            setIsSaving(false);
        }
    };

    return (
        <div className="space-y-4">
            <div className="text-center">
                <p className="text-sm font-bold text-gray-900">
                    {stage === 'draw' ? 'Step 1: Draw New 3x3 Pattern' : 'Step 2: Draw Again to Confirm'}
                </p>
                <p className="text-xs text-gray-500 mt-0.5">
                    {stage === 'draw'
                        ? `Connect at least ${MIN_PATTERN_NODES} dots with your mouse or finger.`
                        : 'Repeat the exact same pattern to save it.'}
                </p>
            </div>

            {message && (
                <div className="p-3 bg-red-50 border border-red-100 rounded-xl flex items-center gap-2 text-xs font-medium text-red-600">
                    <AlertCircle className="w-4 h-4 shrink-0" />
                    <p>{message}</p>
                </div>
            )}

            {gridStatus === 'success' && isSaving && (
                <div className="p-3 bg-green-50 border border-green-100 rounded-xl flex items-center justify-center gap-2 text-xs font-medium text-green-700">
                    <Loader2 className="w-4 h-4 animate-spin" />
                    Saving pattern...
                </div>
            )}

            {stage === 'confirm' && !message && !isSaving && (
                <div className="p-2.5 bg-teal-50 border border-teal-100 rounded-xl flex items-center justify-center gap-2 text-xs font-semibold text-teal-800">
                    <CheckCircle2 className="w-4 h-4 text-teal-600 shrink-0" />
                    Pattern captured — now draw it again to confirm.
                </div>
            )}

            <PatternGrid
                disabled={isSaving}
                status={gridStatus}
                onComplete={handlePatternDrawn}
                onTooShort={() => {
                    setGridStatus('error');
                    setMessage(`Connect at least ${MIN_PATTERN_NODES} dots.`);
                    setTimeout(() => setGridStatus('idle'), 600);
                }}
            />

            <div className="flex items-center justify-center gap-4">
                {stage === 'confirm' && (
                    <button
                        type="button"
                        onClick={() => {
                            setStage('draw');
                            setFirstPattern(null);
                            setMessage(null);
                            setGridStatus('idle');
                        }}
                        className="text-xs font-semibold text-primary-600 hover:text-primary-700"
                    >
                        Start Over
                    </button>
                )}
                {onCancel && (
                    <button
                        type="button"
                        onClick={onCancel}
                        className="text-xs font-semibold text-gray-500 hover:text-gray-700"
                    >
                        {cancelLabel}
                    </button>
                )}
            </div>
        </div>
    );
}
