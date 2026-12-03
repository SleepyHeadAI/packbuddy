import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import '@fontsource-variable/inter/wght.css';
import './styles.css';

const root = createRoot(document.getElementById('root')!);

// App (and Firebase) load lazily so a missing build configuration shows a message instead of a blank page.
import('./App').then(
  ({ default: App }) => root.render(<StrictMode><App /></StrictMode>),
  (err: Error) => root.render(<main className="login"><div className="card"><h1>PackBuddy Yönetim Paneli</h1><p className="notice danger">{err.message}</p></div></main>),
);
