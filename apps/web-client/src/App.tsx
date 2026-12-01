// /apps/web-client/src/App.tsx
/* =============================================================================
   ENRUTADOR PRINCIPAL Y JERARQUÍA DE CONTEXTOS (App.tsx)
   ============================================================================= */

import React from 'react';
import { BrowserRouter, Routes, Route, Navigate, useLocation, useParams } from 'react-router-dom';
import { TenantProvider, useConfig } from './context/tenant_context';
import { PedidoProvider } from './context/pedido_context';

/* --- Páginas Principales --- */
import MaintenancePage from './pages/maintenance/MaintenancePage';
import LandingPage from './pages/landing/LlandingPage';
// <!> Importación del orquestador de detalle de producto
import { ProductoDetallePage } from './pages/productodetalle/ProductoDetallePage';

/* --- Herramienta de Desarrollo --- */
import { TenantStudioDrawer } from './components/studio/TenantStudioDrawer';

/* =============================================================================
   SUB-COMPONENTE: ADAPTADOR DE RUTA PARA DETALLE DE PRODUCTO
   ============================================================================= */
/**
 * Componente puente (`ProductoDetalleWrapper`).
 * 
 * Extrae el objeto de producto transportado en el estado de navegación (`location.state`).
 * Si el usuario recarga la página (F5) o entra directo por link externo, detecta la
 * ausencia del objeto y redirige de forma segura al catálogo sin romper la aplicación.
 *
 * @component
 * @returns {JSX.Element} Vista de detalle o redirección segura a la raíz.
 */
const ProductoDetalleWrapper: React.FC = () => {
  const location = useLocation();
  const { id } = useParams<{ id: string }>();
  const producto = location.state?.producto;

  // Si no hay producto en memoria (ej: recarga de página), vuelve al catálogo con el ancla del producto
  if (!producto) {
    return <Navigate to={`/#prod-${id || ''}`} replace />;
  }

  return <ProductoDetallePage producto={producto} />;
};

/* =============================================================================
   ENRUTADOR INTERNO (AppRoutes)
   ============================================================================= */
/**
 * Enrutador que evalúa la bandera de mantenimiento y renderiza el árbol de rutas.
 * 
 * @component
 * @returns {JSX.Element} Árbol de navegación activo.
 */
const AppRoutes: React.FC = () => {
  const { config, isLoading } = useConfig() as any;
  const isDevMode = import.meta.env.DEV;

  /* 
     1. GUARDIA DE CARGA EN RUNTIME:
     Mientras el cliente descarga '/config/client_info.json', se renderiza un
     indicador con los tokens semánticos dinámicos para evitar parpadeos visuales.
  */
  if (isLoading || !config) {
    return (
      <div className={`
        /* --- Posición --- */
        flex                         /* Layout flexible */
        items-center                 /* Centrado vertical */
        justify-center               /* Centrado horizontal */

        /* --- Dimensiones --- */
        w-full                       /* Ocupa todo el ancho */
        min-h-screen                 /* Pantalla completa */

        /* --- Colores --- */
        bg-vete-dark                 /* Fondo oscuro del tema activo */
      `}>
        <div className={`
          /* --- Dimensiones --- */
          w-10                         /* Ancho del spinner */
          h-10                         /* Alto del spinner */
          border-4                     /* Grosor del trazo */
          rounded-full                 /* Forma circular */

          /* --- Colores --- */
          border-vete-primary          /* Color de marca primario */
          border-t-transparent        /* Vértice transparente para efecto rotativo */

          /* --- Animación --- */
          animate-spin                 /* Rotación continua */
        `} />
      </div>
    );
  }

  /* 
     2. EVALUACIÓN DEL MODO MANTENIMIENTO:
     Controlado directamente por la clave 'features.is_maintenance' de client_info.json.
  */
  const isMaintenance = config?.features?.is_maintenance ?? false;

  return (
    <BrowserRouter>
      <Routes>
        {/* 1. Ruta Raíz: Landing comercial o pantalla de mantenimiento */}
        <Route
          path="/"
          element={isMaintenance ? <MaintenancePage /> : <LandingPage />}
        />

        {/* <!> 2. Ruta de Detalle Extendido de Producto con Galería */}
        <Route
          path="/producto/:id"
          element={<ProductoDetalleWrapper />}
        />

        {/* 3. Ruta de Revisión: Bypass para verificar landing en cualquier momento */}
        <Route path="/revision" element={<LandingPage />} />

        {/* 4. Ruta de Estudio: Solo activa en entorno de desarrollo (npm run dev) */}
        {isDevMode ? (
          <Route
            path="/configuracion"
            element={
              <>
                <LandingPage />
                <TenantStudioDrawer />
              </>
            }
          />
        ) : (
          <Route path="/configuracion" element={<Navigate to="/" replace />} />
        )}

        {/* 5. Fallback global: Redirige cualquier ruta no reconocida al inicio */}
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </BrowserRouter>
  );
};

/* =============================================================================
   COMPONENTE RAÍZ (App)
   ============================================================================= */
/**
 * Punto de entrada principal con inyección de contextos globales (Multi-tenant y Carrito).
 *
 * @component
 * @returns {React.JSX.Element}
 */
export default function App(): React.JSX.Element {
  return (
    <TenantProvider>
      <PedidoProvider>
        <AppRoutes />
      </PedidoProvider>
    </TenantProvider>
  );
}