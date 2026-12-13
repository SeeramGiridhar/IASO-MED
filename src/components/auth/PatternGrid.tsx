import { useRef, useState } from 'react';
import { MIN_PATTERN_NODES, getIntermediateNode } from '../../lib/patternLock';

interface PatternGridProps {
    disabled?: boolean;
    status?: 'idle' | 'error' | 'success';
    onComplete: (nodes: number[]) => void;
    onTooShort?: () => void;
}

const NODE_COORDS = Array.from({ length: 9 }, (_, i) => ({
    index: i,
    x: 40 + (i % 3) * 80,
    y: 40 + Math.floor(i / 3) * 80,
}));

const HIT_RADIUS = 26;

export default function PatternGrid({
    disabled = false,
    status = 'idle',
    onComplete,
    onTooShort,
}: PatternGridProps) {
    const svgRef = useRef<SVGSVGElement>(null);
    const activeNodesRef = useRef<number[]>([]);
    const [activeNodes, setActiveNodes] = useState<number[]>([]);
    const [isDrawing, setIsDrawing] = useState(false);
    const [pointerPos, setPointerPos] = useState<{ x: number; y: number } | null>(null);

    const getSvgCoords = (clientX: number, clientY: number) => {
        const svg = svgRef.current;
        if (!svg) return null;
        const rect = svg.getBoundingClientRect();
        if (!rect.width || !rect.height) return null;
        return {
            x: ((clientX - rect.left) / rect.width) * 240,
            y: ((clientY - rect.top) / rect.height) * 240,
        };
    };

    const findHitNode = (x: number, y: number): number | null => {
        for (const node of NODE_COORDS) {
            const dx = x - node.x;
            const dy = y - node.y;
            if (dx * dx + dy * dy <= HIT_RADIUS * HIT_RADIUS) {
                return node.index;
            }
        }
        return null;
    };

    const appendHitNode = (hit: number) => {
        const current = activeNodesRef.current;
        if (current.includes(hit)) return;

        const next = [...current];
        if (next.length > 0) {
            const mid = getIntermediateNode(next[next.length - 1], hit);
            if (mid !== null && !next.includes(mid)) {
                next.push(mid);
            }
        }
        next.push(hit);
        activeNodesRef.current = next;
        setActiveNodes(next);
    };

    const handlePointerDown = (e: React.PointerEvent<SVGSVGElement>) => {
        if (disabled) return;
        e.preventDefault();
        e.currentTarget.setPointerCapture(e.pointerId);

        const pos = getSvgCoords(e.clientX, e.clientY);
        if (!pos) return;

        activeNodesRef.current = [];
        setActiveNodes([]);
        setIsDrawing(true);
        setPointerPos(pos);

        const hit = findHitNode(pos.x, pos.y);
        if (hit !== null) {
            appendHitNode(hit);
        }
    };

    const handlePointerMove = (e: React.PointerEvent<SVGSVGElement>) => {
        if (!isDrawing || disabled) return;
        const pos = getSvgCoords(e.clientX, e.clientY);
        if (!pos) return;

        setPointerPos(pos);
        const hit = findHitNode(pos.x, pos.y);
        if (hit !== null) {
            appendHitNode(hit);
        }
    };

    const finishDrawing = () => {
        if (!isDrawing) return;
        setIsDrawing(false);
        setPointerPos(null);

        const completed = activeNodesRef.current;
        if (completed.length === 0) return;

        if (completed.length < MIN_PATTERN_NODES) {
            onTooShort?.();
            activeNodesRef.current = [];
            setActiveNodes([]);
            return;
        }

        onComplete(completed);
        activeNodesRef.current = [];
        setActiveNodes([]);
    };

    const strokeColor =
        status === 'error' ? '#dc2626' : status === 'success' ? '#16a34a' : '#0d9488';

    const ringBg =
        status === 'error'
            ? 'rgba(220, 38, 38, 0.14)'
            : status === 'success'
                ? 'rgba(22, 163, 74, 0.14)'
                : 'rgba(13, 148, 136, 0.14)';

    const pointsAttr = activeNodes
        .map((idx) => {
            const c = NODE_COORDS[idx];
            return `${c.x},${c.y}`;
        })
        .join(' ');

    const lastNode = activeNodes.length > 0 ? NODE_COORDS[activeNodes[activeNodes.length - 1]] : null;

    return (
        <div className="flex flex-col items-center select-none">
            <svg
                ref={svgRef}
                viewBox="0 0 240 240"
                role="application"
                aria-label="3 by 3 security pattern grid"
                onPointerDown={handlePointerDown}
                onPointerMove={handlePointerMove}
                onPointerUp={finishDrawing}
                onPointerCancel={finishDrawing}
                className={`w-60 h-60 rounded-3xl bg-gray-50 border-2 touch-none ${
                    status === 'error'
                        ? 'border-red-300 bg-red-50/30'
                        : status === 'success'
                            ? 'border-green-300 bg-green-50/30'
                            : 'border-gray-200'
                } ${disabled ? 'opacity-60 cursor-not-allowed' : 'cursor-crosshair'}`}
            >
                {activeNodes.length >= 2 && (
                    <polyline
                        points={pointsAttr}
                        fill="none"
                        stroke={strokeColor}
                        strokeWidth={5}
                        strokeLinecap="round"
                        strokeLinejoin="round"
                    />
                )}

                {isDrawing && lastNode && pointerPos && (
                    <line
                        x1={lastNode.x}
                        y1={lastNode.y}
                        x2={pointerPos.x}
                        y2={pointerPos.y}
                        stroke={strokeColor}
                        strokeWidth={4}
                        strokeLinecap="round"
                        strokeOpacity={0.5}
                    />
                )}

                {NODE_COORDS.map((node) => {
                    const orderIdx = activeNodes.indexOf(node.index);
                    const selected = orderIdx !== -1;
                    return (
                        <g key={node.index}>
                            {selected && (
                                <circle
                                    cx={node.x}
                                    cy={node.y}
                                    r={22}
                                    fill={ringBg}
                                    stroke={strokeColor}
                                    strokeWidth={2}
                                />
                            )}
                            <circle
                                cx={node.x}
                                cy={node.y}
                                r={selected ? 9 : 7}
                                fill={selected ? strokeColor : '#cbd5e1'}
                            />
                            {!selected && (
                                <circle
                                    cx={node.x}
                                    cy={node.y}
                                    r={18}
                                    fill="transparent"
                                    stroke="#e2e8f0"
                                    strokeWidth={1.5}
                                />
                            )}
                        </g>
                    );
                })}
            </svg>
            <p className="mt-2.5 text-xs font-medium text-gray-500">
                Drag across at least {MIN_PATTERN_NODES} dots to connect your pattern.
            </p>
        </div>
    );
}
