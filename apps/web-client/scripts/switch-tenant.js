/**
 * @file switch-tenant.js
 * @description Orquestador de Sincronización de Identidad, Assets y Variables Vite Multi-tenant.
 */

import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const TENANT_ALIASES = {
  valeria: 'veterinariabeltrameli',
  veterinaria: 'veterinariabeltrameli',
  apjoya: 'apjoyas',
};

const RAW_TENANT = process.argv[2] || '_template';
const TENANT_NAME = TENANT_ALIASES[RAW_TENANT.toLowerCase()] || RAW_TENANT;

const PATHS = {
  appRoot: path.resolve(__dirname, '..'),
  rootClients: path.resolve(__dirname, '../../../clients'),
  clientSource: path.resolve(__dirname, `../../../clients/${TENANT_NAME}`),
  publicConfig: path.resolve(__dirname, '../public/config'),
  publicTenant: path.resolve(__dirname, '../public/tenant'),
};

const validateTenantExistence = (clientDir, tenantName) => {
  if (!fs.existsSync(clientDir)) {
    console.error(`\n❌ ERROR: No se encontró la carpeta del cliente: "${tenantName}"`);
    console.log(`📁 Ruta buscada: ${clientDir}`);
    console.log('\nClientes disponibles en /clients:');

    if (fs.existsSync(PATHS.rootClients)) {
      const availableClients = fs.readdirSync(PATHS.rootClients).filter((file) => {
        return fs.statSync(path.join(PATHS.rootClients, file)).isDirectory();
      });
      availableClients.forEach((client) => console.log(`  - ${client}`));
    }

    process.exit(1);
  }
};

const preparePublicDirectories = () => {
  fs.mkdirSync(PATHS.publicConfig, { recursive: true });
  if (fs.existsSync(PATHS.publicTenant)) {
    fs.rmSync(PATHS.publicTenant, { recursive: true, force: true });
  }
  fs.mkdirSync(PATHS.publicTenant, { recursive: true });
};

const syncConfigurationFile = (sourceDir, targetDir) => {
  const sourceConfigFile = path.join(sourceDir, 'config.json');
  const targetConfigFile = path.join(targetDir, 'client_info.json');

  if (fs.existsSync(sourceConfigFile)) {
    fs.copyFileSync(sourceConfigFile, targetConfigFile);
  } else {
    console.warn(`⚠️ Advertencia: No se encontró "config.json" en ${sourceDir}`);
  }
};

const syncMediaAssets = (sourceDir, targetDir) => {
  const sourceAssetsDir = path.join(sourceDir, 'assets');

  if (fs.existsSync(sourceAssetsDir)) {
    fs.cpSync(sourceAssetsDir, targetDir, { recursive: true });
  } else {
    console.warn(`⚠️ Advertencia: No se encontró la carpeta "assets" en ${sourceDir}`);
  }
};

/**
 * Parsea un archivo .env ignorando comentarios (#) y comillas simples/dobles.
 */
const parseEnvFile = (filePath) => {
  const vars = {};
  if (!fs.existsSync(filePath)) return vars;

  const lines = fs.readFileSync(filePath, 'utf-8').split(/\r?\n/);
  for (const rawLine of lines) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;

    const eqIdx = line.indexOf('=');
    if (eqIdx === -1) continue;

    const key = line.slice(0, eqIdx).trim();
    let val = line.slice(eqIdx + 1).trim();

    // Quita comentarios inline fuera de comillas
    if (!(val.startsWith('"') && val.endsWith('"')) && !(val.startsWith("'") && val.endsWith("'"))) {
      val = val.replace(/\s+#.*$/, '').trim();
    } else {
      val = val.slice(1, -1);
    }

    vars[key] = val;
  }
  return vars;
};

/**
 * Genera apps/web-client/.env solo con variables seguras para Vite.
 * Prioriza clients/<tenant>/.env y usa .env.<tenant> como fallback temporal.
 */
const syncViteEnvFile = (sourceDir, appRoot, tenantName) => {
  const unifiedEnvPath = path.join(sourceDir, '.env');
  const legacyWebEnvPath = path.join(appRoot, `.env.${tenantName}`);
  const targetWebEnvPath = path.join(appRoot, '.env');

  let sourceLabel = 'defaults';
  let envVars = {};

  if (fs.existsSync(unifiedEnvPath)) {
    envVars = parseEnvFile(unifiedEnvPath);
    sourceLabel = `clients/${tenantName}/.env`;
  } else if (fs.existsSync(legacyWebEnvPath)) {
    envVars = parseEnvFile(legacyWebEnvPath);
    sourceLabel = `apps/web-client/.env.${tenantName} (legacy)`;
  }

  const tenantId = envVars.VITE_TENANT_ID || envVars.TENANT_SLUG || envVars.TENANT_ID || tenantName;
  const backendPort = envVars.VITE_BACKEND_PORT || envVars.APP_PORT || '8001';
  const frontendPort = envVars.VITE_FRONTEND_PORT || '5173';
  const apiUrl = envVars.VITE_API_URL || '/api';

  const content = [
    `# Generado automáticamente por switch-tenant.js desde ${sourceLabel}`,
    `VITE_TENANT_ID=${tenantId}`,
    `VITE_BACKEND_PORT=${backendPort}`,
    `VITE_FRONTEND_PORT=${frontendPort}`,
    `VITE_API_URL=${apiUrl}`,
    '',
  ].join('\n');

  fs.writeFileSync(targetWebEnvPath, content, 'utf-8');
  console.log(`🔧 .env de Vite actualizado desde: ${sourceLabel} (API -> :${backendPort})`);
};

const runTenantSwitch = () => {
  console.log(`\n⏳ Sincronizando entorno para el cliente: [${TENANT_NAME}]...`);

  validateTenantExistence(PATHS.clientSource, TENANT_NAME);
  preparePublicDirectories();
  syncConfigurationFile(PATHS.clientSource, PATHS.publicConfig);
  syncMediaAssets(PATHS.clientSource, PATHS.publicTenant);
  syncViteEnvFile(PATHS.clientSource, PATHS.appRoot, TENANT_NAME);

  console.log(`✅ Tenant [${TENANT_NAME}] sincronizado con éxito en /public\n`);
};

runTenantSwitch();