export const MIN_PATTERN_NODES = 4;

const UNLOCKED_KEY_PREFIX = 'iaso_pattern_unlocked_';

/**
 * Returns the skipped middle node when jumping straight across a row, column, or diagonal on a 3x3 grid.
 */
export function getIntermediateNode(from: number, to: number): number | null {
    const r1 = Math.floor(from / 3);
    const c1 = from % 3;
    const r2 = Math.floor(to / 3);
    const c2 = to % 3;

    if ((r1 + r2) % 2 === 0 && (c1 + c2) % 2 === 0) {
        const midR = (r1 + r2) / 2;
        const midC = (c1 + c2) / 2;
        const mid = midR * 3 + midC;
        if (mid !== from && mid !== to) return mid;
    }
    return null;
}

export function patternsMatch(a: number[], b: number[]): boolean {
    if (a.length !== b.length) return false;
    return a.every((node, index) => node === b[index]);
}

export async function hashPattern(userId: string, nodes: number[]): Promise<string> {
    const payload = `${userId}:${nodes.join('-')}`;
    const bytes = new TextEncoder().encode(payload);
    const digest = await window.crypto.subtle.digest('SHA-256', bytes);
    return Array.from(new Uint8Array(digest))
        .map((b) => b.toString(16).padStart(2, '0'))
        .join('');
}

export function isSessionPatternUnlocked(userId: string): boolean {
    if (typeof window === 'undefined') return true;
    try {
        return window.sessionStorage.getItem(`${UNLOCKED_KEY_PREFIX}${userId}`) === 'true';
    } catch {
        return false;
    }
}

export function setSessionPatternUnlocked(userId: string, unlocked: boolean): void {
    if (typeof window === 'undefined') return;
    try {
        const key = `${UNLOCKED_KEY_PREFIX}${userId}`;
        if (unlocked) {
            window.sessionStorage.setItem(key, 'true');
        } else {
            window.sessionStorage.removeItem(key);
        }
    } catch {
        // Ignore storage restrictions
    }
}
