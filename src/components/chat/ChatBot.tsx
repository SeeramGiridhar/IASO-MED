import { useState, useRef, useEffect } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { MessageCircle, X, Send, Bot, User, Loader2, Minus, Maximize2 } from 'lucide-react';
import { clsx } from 'clsx';
import { useAuth } from '../../context/AuthContext';
import { supabase } from '../../lib/supabase';
import { normalizePreferredLanguage } from '../../lib/utils';

const CHAT_TIMEOUT_MS = 25000;

interface Message {
    role: 'user' | 'assistant';
    content: string;
    timestamp: Date;
}

function renderInlineBold(text: string) {
    const parts = text.split(/(\*\*[^*]+\*\*)/g);
    return parts.map((part, i) => {
        if (part.startsWith('**') && part.endsWith('**')) {
            return <strong key={i} className="font-semibold text-gray-900">{part.slice(2, -2)}</strong>;
        }
        return part;
    });
}

function renderFormattedMessage(content: string) {
    const lines = content.split('\n');
    return (
        <div className="space-y-1.5">
            {lines.map((rawLine, idx) => {
                const line = rawLine.trim();
                if (!line) return <div key={idx} className="h-1" />;
                if (line === '***' || line === '---') {
                    return <hr key={idx} className="border-gray-200 my-1.5" />;
                }
                if (line.startsWith('### ')) {
                    return <p key={idx} className="font-bold text-gray-900 text-xs uppercase tracking-wide pt-1">{renderInlineBold(line.slice(4))}</p>;
                }
                if (line.startsWith('## ')) {
                    return <p key={idx} className="font-bold text-gray-900 text-sm pt-1">{renderInlineBold(line.slice(3))}</p>;
                }
                if (/^[*-]\s+/.test(line)) {
                    return (
                        <div key={idx} className="flex items-start gap-1.5 pl-1">
                            <span className="text-primary-600 font-bold leading-5">•</span>
                            <span>{renderInlineBold(line.replace(/^[*-]\s+/, ''))}</span>
                        </div>
                    );
                }
                return <p key={idx}>{renderInlineBold(line)}</p>;
            })}
        </div>
    );
}

export default function ChatBot({ initialOpen = false }: { initialOpen?: boolean }) {
    const { user } = useAuth();
    const [isOpen, setIsOpen] = useState(initialOpen);
    const [isMinimized, setIsMinimized] = useState(false);
    const [input, setInput] = useState('');
    const [messages, setMessages] = useState<Message[]>([
        {
            role: 'assistant',
            content: 'Hello! I am IASO AI, your personal health assistant. How can I help you today?',
            timestamp: new Date()
        }
    ]);
    const [isLoading, setIsLoading] = useState(false);
    const messagesEndRef = useRef<HTMLDivElement>(null);

    const scrollToBottom = () => {
        messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
    };

    useEffect(() => {
        if (isOpen && !isMinimized) {
            scrollToBottom();
        }
    }, [messages, isOpen, isMinimized]);

    useEffect(() => {
        const handleOpenChat = (e: Event) => {
            const customEvent = e as CustomEvent<{ message?: string }>;
            setIsOpen(true);
            setIsMinimized(false);
            if (customEvent.detail?.message) {
                setInput(customEvent.detail.message);
            }
        };

        window.addEventListener('open-iaso-chat', handleOpenChat);
        return () => window.removeEventListener('open-iaso-chat', handleOpenChat);
    }, []);

    const cleanChatText = (text: string): string =>
        text
            .replace(/^#{1,6}\s+/gm, '')
            .replace(/^\s*[-*]\s+/gm, '• ')
            .replace(/\*\*([^*]+)\*\*/g, '$1')
            .replace(/__([^_]+)__/g, '$1')
            .replace(/\*([^\s*][^*\n]*?[^\s*]|\S)\*/g, '$1')
            .replace(/`([^`]+)`/g, '$1')
            .replace(/\n{3,}/g, '\n\n')
            .trim();

    const getDemoResponse = (userInput: string): string => {
        const query = userInput.toLowerCase();

        if (query.includes('blood') || query.includes('test') || query.includes('lab')) {
            return "I can help explain blood tests like CBC, lipid panels, and glucose. Upload your report in 'Upload Report' for a quick summary, or consult a doctor if anything looks off.";
        } else if (query.includes('report') || query.includes('analysis')) {
            return "You can upload your lab report in the 'Upload Report' section for an easy summary, or share it with one of our verified doctors.";
        } else if (query.includes('appointment') || query.includes('doctor')) {
            return "Go to 'Find Doctors' to search verified specialists and book an appointment.";
        } else if (query.includes('help') || query.includes('how')) {
            return "I can help you:\n• Understand medical reports & blood tests\n• Find doctors & book appointments\n• Answer general health questions";
        } else {
            return "I can help explain symptoms, lab reports, or help you book a doctor. What would you like help with?";
        }
    };

    const handleSend = async () => {
        if (!input.trim() || isLoading) return;

        const userMessage: Message = {
            role: 'user',
            content: input.trim(),
            timestamp: new Date()
        };

        setMessages(prev => [...prev, userMessage]);
        setInput('');
        setIsLoading(true);

        try {
            // Build recent conversation history for Gemini (trimmed to keep request payload small)
            const conversationHistory = messages
                .slice(-6)
                .map(m => `${m.role === 'user' ? 'User' : 'Model'}: ${m.content}`)
                .join('\n');

            const storedLang = typeof window !== 'undefined' ? window.localStorage.getItem('iaso_preferred_language') : null;
            const preferredLanguage = user?.preferredLanguage || normalizePreferredLanguage(storedLang);

            // Avoid an unnecessary 401 round-trip when browsing public pages while signed out
            const { data: { session } } = await supabase.auth.getSession();
            if (!session?.access_token) {
                const helperReply = `${getDemoResponse(userMessage.content)}\n\nPlease sign in for live personalized AI answers.`;
                setMessages(prev => [...prev, {
                    role: 'assistant',
                    content: helperReply,
                    timestamp: new Date()
                }]);
                return;
            }

            // Call secure, authenticated server-side endpoint (/api/chat) with explicit timeout
            const controller = new AbortController();
            const timer = setTimeout(() => controller.abort(), CHAT_TIMEOUT_MS);
            try {
                const apiRes = await fetch('/api/chat', {
                    method: 'POST',
                    headers: {
                        'Content-Type': 'application/json',
                        Authorization: `Bearer ${session.access_token}`,
                    },
                    body: JSON.stringify({
                        message: userMessage.content,
                        history: conversationHistory,
                        preferredLanguage,
                    }),
                    signal: controller.signal,
                });

                const data = await apiRes.json().catch(() => ({}));
                if (apiRes.ok && data.text) {
                    setMessages(prev => [...prev, {
                        role: 'assistant',
                        content: cleanChatText(data.text),
                        timestamp: new Date()
                    }]);
                    return;
                }

                if (apiRes.status === 401) {
                    setMessages(prev => [...prev, {
                        role: 'assistant',
                        content: `${getDemoResponse(userMessage.content)}\n\nYour session expired. Please sign in again for live AI answers.`,
                        timestamp: new Date()
                    }]);
                    return;
                }

                const serverErr = typeof data.error === 'string' && data.error.trim()
                    ? data.error.trim()
                    : 'IASO AI is temporarily busy. Please try again in a few seconds.';
                setMessages(prev => [...prev, {
                    role: 'assistant',
                    content: `${serverErr}\n\nTip: ${getDemoResponse(userMessage.content)}`,
                    timestamp: new Date()
                }]);
                return;
            } catch (fetchErr: unknown) {
                const isTimeout = fetchErr instanceof Error && fetchErr.name === 'AbortError';
                setMessages(prev => [...prev, {
                    role: 'assistant',
                    content: isTimeout
                        ? 'The AI response took too long and timed out. Please try again in a few seconds.'
                        : 'Unable to reach the AI service right now. Please check your connection and try again.',
                    timestamp: new Date()
                }]);
                return;
            } finally {
                clearTimeout(timer);
            }
        } catch (error: unknown) {
            console.error('Chat error:', error);

            const errorMessage: Message = {
                role: 'assistant',
                content: "I'm sorry, I encountered an error reaching the health assistant service. Please try again later.",
                timestamp: new Date()
            };
            setMessages(prev => [...prev, errorMessage]);
        } finally {
            setIsLoading(false);
        }
    };

    return (
        <div className="fixed bottom-6 right-6 z-9999 font-outfit">
            <AnimatePresence>
                {isOpen && (
                    <motion.div
                        initial={{ opacity: 0, scale: 0.9, y: 20 }}
                        animate={{
                            opacity: 1,
                            scale: 1,
                            y: 0,
                            height: isMinimized ? '64px' : '600px',
                            width: '400px'
                        }}
                        exit={{ opacity: 0, scale: 0.9, y: 20 }}
                        className={clsx(
                            "bg-white rounded-4xl shadow-2xl border border-gray-100 flex flex-col overflow-hidden mb-4",
                            isMinimized && "rounded-full"
                        )}
                    >
                        {/* Header */}
                        <div className="p-4 bg-primary-600 text-white flex items-center justify-between">
                            <div className="flex items-center gap-3">
                                <div className="w-10 h-10 bg-white/20 backdrop-blur-md rounded-xl flex items-center justify-center">
                                    <Bot className="w-6 h-6" />
                                </div>
                                <div>
                                    <h3 className="font-bold text-sm leading-tight">IASO AI Assistant</h3>
                                    <div className="flex items-center gap-1.5">
                                        <div className="w-2 h-2 rounded-full bg-green-400 animate-pulse" />
                                        <span className="text-[10px] text-primary-100 font-semibold uppercase tracking-wider">Online</span>
                                    </div>
                                </div>
                            </div>
                            <div className="flex items-center gap-1">
                                <button
                                    onClick={() => setIsMinimized(!isMinimized)}
                                    aria-label={isMinimized ? 'Expand chat' : 'Minimize chat'}
                                    className="p-1.5 hover:bg-white/10 rounded-lg transition-colors text-white/80 hover:text-white"
                                >
                                    {isMinimized ? <Maximize2 className="w-4 h-4" /> : <Minus className="w-4 h-4" />}
                                </button>
                                <button
                                    onClick={() => setIsOpen(false)}
                                    aria-label="Close chat"
                                    className="p-1.5 hover:bg-white/10 rounded-lg transition-colors text-white/80 hover:text-white"
                                >
                                    <X className="w-4 h-4" />
                                </button>
                            </div>
                        </div>

                        {!isMinimized && (
                            <>
                                {/* Messages Container */}
                                <div className="flex-1 p-4 overflow-y-auto space-y-4 no-scrollbar">
                                    {messages.map((message, index) => (
                                        <div
                                            key={index}
                                            className={clsx(
                                                "flex gap-3 max-w-[85%]",
                                                message.role === 'user' ? "ml-auto flex-row-reverse" : "mr-auto"
                                            )}
                                        >
                                            <div className={clsx(
                                                "w-8 h-8 rounded-lg flex items-center justify-center shrink-0 text-white text-xs",
                                                message.role === 'user' ? "bg-primary-600" : "bg-gray-100 text-gray-600"
                                            )}>
                                                {message.role === 'user' ? <User className="w-4 h-4" /> : <Bot className="w-4 h-4 text-primary-600" />}
                                            </div>
                                            <div className={clsx(
                                                "p-3.5 rounded-2xl text-sm leading-relaxed",
                                                message.role === 'user'
                                                    ? "bg-primary-600 text-white rounded-tr-none shadow-sm whitespace-pre-line"
                                                    : "bg-gray-50 text-gray-800 rounded-tl-none border border-gray-100"
                                            )}>
                                                {message.role === 'user' ? message.content : renderFormattedMessage(message.content)}
                                                <div className={clsx(
                                                    "text-[9px] mt-1 text-right",
                                                    message.role === 'user' ? "text-primary-200" : "text-gray-400"
                                                )}>
                                                    {message.timestamp.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                                                </div>
                                            </div>
                                        </div>
                                    ))}
                                    {isLoading && (
                                        <div className="flex gap-3 max-w-[85%] mr-auto items-center">
                                            <div className="w-8 h-8 rounded-lg bg-gray-100 flex items-center justify-center text-primary-600">
                                                <Bot className="w-4 h-4" />
                                            </div>
                                            <div className="p-4 bg-gray-50 rounded-2xl rounded-tl-none border border-gray-100">
                                                <Loader2 className="w-4 h-4 text-primary-600 animate-spin" />
                                            </div>
                                        </div>
                                    )}
                                    <div ref={messagesEndRef} />
                                </div>

                                {/* Footer / Input */}
                                <div className="p-3 bg-white border-t border-gray-100">
                                    <form
                                        onSubmit={(e) => {
                                            e.preventDefault();
                                            handleSend();
                                        }}
                                        className="flex items-center gap-2"
                                    >
                                        <input
                                            type="text"
                                            placeholder="Ask anything about reports or symptoms..."
                                            value={input}
                                            onChange={(e) => setInput(e.target.value)}
                                            className="flex-1 px-4 py-2.5 bg-gray-50 border border-gray-200 rounded-xl text-sm focus:outline-none focus:border-primary-500 font-medium"
                                        />
                                        <button
                                            type="submit"
                                            disabled={!input.trim() || isLoading}
                                            aria-label="Send message"
                                            className="p-2.5 bg-primary-600 text-white rounded-xl hover:bg-primary-700 disabled:opacity-50 disabled:pointer-events-none transition-all shadow-md shadow-primary-500/20"
                                        >
                                            <Send className="w-4 h-4" />
                                        </button>
                                    </form>
                                    <p className="text-[10px] text-gray-400 text-center mt-2 font-medium">
                                        AI may make errors. Always consult a licensed healthcare professional.
                                    </p>
                                </div>
                            </>
                        )}
                    </motion.div>
                )}
            </AnimatePresence>

            {!isOpen && (
                <motion.button
                    whileHover={{ scale: 1.05 }}
                    whileTap={{ scale: 0.95 }}
                    onClick={() => setIsOpen(true)}
                    aria-label="Open Health Assistant"
                    className="w-14 h-14 bg-gradient-to-tr from-primary-600 to-primary-500 rounded-full flex items-center justify-center text-white shadow-xl shadow-primary-500/30 hover:shadow-primary-500/50 transition-all border-2 border-white/20"
                >
                    <MessageCircle className="w-6 h-6" />
                </motion.button>
            )}
        </div>
    );
}
