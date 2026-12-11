import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

// https://vite.dev/config/
export default defineConfig({
  plugins: [react()],
  server: {
    // Mirror the Nginx setup so the app and API share an origin in dev too.
    proxy: {
      '/api': 'http://localhost:5003',
    },
  },
})
