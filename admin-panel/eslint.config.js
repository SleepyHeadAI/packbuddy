import js from '@eslint/js';
import reactHooks from 'eslint-plugin-react-hooks';
import globals from 'globals';
import tseslint from 'typescript-eslint';

// Blaze cost guard: Firestore is read only through src/lib/reads.ts (limit(25) pages, count()/sum()
// aggregations, read counter). Live listeners are not allowed anywhere.
const FIRESTORE_READS = ['onSnapshot', 'getDocs', 'getDoc', 'getDocsFromServer', 'getDocFromServer',
  'getCountFromServer', 'getAggregateFromServer', 'loadBundle'];

export default tseslint.config(
  { ignores: ['dist/**', 'node_modules/**', 'public/**'] },
  js.configs.recommended,
  ...tseslint.configs.recommended,
  {
    files: ['**/*.{ts,tsx}'],
    languageOptions: { globals: globals.browser },
    plugins: { 'react-hooks': reactHooks },
    rules: {
      ...reactHooks.configs.recommended.rules,
      '@typescript-eslint/no-explicit-any': 'error',
      eqeqeq: 'error',
      'no-console': ['error', { allow: ['warn', 'error'] }],
      'no-restricted-imports': ['error', {
        paths: [{ name: 'firebase/firestore', importNames: FIRESTORE_READS, message: 'Read Firestore through src/lib/reads.ts.' }],
      }],
    },
  },
  {
    files: ['src/lib/reads.ts'],
    rules: {
      'no-restricted-imports': ['error', {
        paths: [{ name: 'firebase/firestore', importNames: ['onSnapshot', 'loadBundle'], message: 'No live listeners (Blaze cost guard).' }],
      }],
    },
  },
);
