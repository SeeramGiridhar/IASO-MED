import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const DIST_DIR = path.resolve(process.cwd(), 'dist');
const SSR_DIR = path.resolve(process.cwd(), 'dist-ssr');
const isGitHubPages = process.env.GITHUB_ACTIONS === 'true' || process.env.GITHUB_PAGES === 'true';

const PUBLIC_ROUTES = [
  {
    path: '/',
    title: 'IASO Med | Understand Your Medical Reports with AI',
    description:
      'IASO Med uses multimodal AI to explain blood tests, lab panels, and clinical reports in plain language and connect you with verified specialists.',
  },
  {
    path: '/help',
    title: 'Help Center & FAQs | IASO Med',
    description:
      'Get answers on uploading medical lab reports, reading AI biomarker explanations, booking doctor appointments, and protecting your health data.',
  },
  {
    path: '/guide/how-to-read-a-lab-report',
    title: 'How to Read a Lab Report: Units, Ranges & Flags | IASO Med',
    description:
      'Learn how to read a medical lab report step by step. Understand test units, reference ranges, high/low flags, and common blood test abbreviations with a sample report.',
  },
  {
    path: '/privacy',
    title: 'Privacy Policy | IASO Med',
    description:
      'Read how IASO Med protects Protected Health Information (PHI) with AES-256 encryption, PostgreSQL Row-Level Security, and expiring signed report links.',
  },
  {
    path: '/terms',
    title: 'Terms of Service & Medical Disclaimer | IASO Med',
    description:
      'Review IASO Med terms of service, patient and clinician responsibilities, and our medical AI educational disclaimer.',
  },
  {
    path: '/hipaa',
    title: 'HIPAA Compliance & Security Architecture | IASO Med',
    description:
      'Explore IASO Med administrative, physical, and technical safeguards designed for HIPAA-ready healthcare data privacy and security.',
  },
];

const NOT_FOUND_ROUTE = {
  path: '/404',
  title: 'Page Not Found (404) | IASO Med',
  description: 'The requested page could not be found on IASO Med.',
  robots: 'noindex, nofollow',
};

const SITE_ORIGIN = 'https://iaso-med.vercel.app';

function escapeAttr(str) {
  return str.replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}

function injectRouteHtml(template, route, appHtml) {
  let html = template;

  // Replace <title>...</title>
  html = html.replace(/<title>[\s\S]*?<\/title>/i, `<title>${escapeAttr(route.title)}</title>`);

  // Replace <meta name="description" ...>
  html = html.replace(
    /<meta\s+name="description"\s+content="[^"]*"\s*\/?>/i,
    `<meta name="description" content="${escapeAttr(route.description)}">`
  );

  // Replace canonical or set noindex for 404
  if (route.robots) {
    html = html.replace(
      /<link\s+rel="canonical"\s+href="[^"]*"\s*\/?>/i,
      `<meta name="robots" content="${escapeAttr(route.robots)}">`
    );
  } else {
    const canonical = route.path === '/' ? `${SITE_ORIGIN}/` : `${SITE_ORIGIN}${route.path}`;
    html = html.replace(
      /<link\s+rel="canonical"\s+href="[^"]*"\s*\/?>/i,
      `<link rel="canonical" href="${canonical}">`
    );
  }

  // Inject prerendered markup into #root
  html = html.replace('<div id="root"></div>', `<div id="root">${appHtml}</div>`);
  return html;
}

async function main() {
  const templatePath = path.join(DIST_DIR, 'index.html');
  const template = fs.readFileSync(templatePath, 'utf-8');

  // Preserve clean SPA shell for dynamic authenticated routes (/login, /patient/*, /doctor/*, /admin/*)
  const spaShellHtml = template.replace(
    /<link\s+rel="canonical"\s+href="[^"]*"\s*\/?>/i,
    '<meta name="robots" content="noindex, nofollow">'
  );
  fs.writeFileSync(path.join(DIST_DIR, '_app.html'), spaShellHtml, 'utf-8');

  const serverEntryPath = pathToFileURL(path.join(SSR_DIR, 'entry-server.js')).href;
  const { render } = await import(serverEntryPath);

  for (const route of PUBLIC_ROUTES) {
    const appHtml = render(route.path);
    const fullHtml = injectRouteHtml(template, route, appHtml);

    if (route.path === '/') {
      fs.writeFileSync(path.join(DIST_DIR, 'index.html'), fullHtml, 'utf-8');
    } else {
      const cleanRel = route.path.replace(/^\/+/, '');
      // Write dist/<route>.html for Vercel cleanUrls: true (200 OK with zero trailing-slash redirects)
      const htmlFile = path.join(DIST_DIR, `${cleanRel}.html`);
      fs.mkdirSync(path.dirname(htmlFile), { recursive: true });
      fs.writeFileSync(htmlFile, fullHtml, 'utf-8');

      // On GitHub Pages, also write dist/<route>/index.html
      if (isGitHubPages) {
        const dirIndexFile = path.join(DIST_DIR, cleanRel, 'index.html');
        fs.mkdirSync(path.dirname(dirIndexFile), { recursive: true });
        fs.writeFileSync(dirIndexFile, fullHtml, 'utf-8');
      }
    }
    console.log(`[prerender] Generated ${route.path}`);
  }

  // On Vercel (not GitHub Pages), overwrite dist/404.html with real 404 page so unknown URLs return HTTP 404
  if (!isGitHubPages) {
    const notFoundAppHtml = render('/__nonexistent_404__');
    const notFoundFullHtml = injectRouteHtml(template, NOT_FOUND_ROUTE, notFoundAppHtml);
    fs.writeFileSync(path.join(DIST_DIR, '404.html'), notFoundFullHtml, 'utf-8');
    console.log('[prerender] Generated dist/404.html for real HTTP 404 responses');
  }

  // Clean up temporary SSR build folder
  fs.rmSync(SSR_DIR, { recursive: true, force: true });
}

main().catch((err) => {
  console.error('[prerender] Failed:', err);
  process.exit(1);
});
