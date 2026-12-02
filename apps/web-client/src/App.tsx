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
// Importación del orquestador de detalle de producto
import { ProductoDetallePage } from './pages/productodetalle/ProductoDetallePage';

/* --- Herramienta de Desarrollo --- */
import { TenantStudioDrawer } from './components/studio/TenantStudioDrawer';

import { useProducts } from './hooks/useProducts';
import { useNavigate } from 'react-router-dom';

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
  const navigate = useNavigate();
  const { id } = useParams<{ id: string }>();
  const { categories, loading } = useProducts();

  // 1. Si vino por navegación interna, lo toma del state
  let producto = location.state?.producto;





  // 2. Si vino por enlace directo o F5, lo busca por ID dentro de las categorías
  if (!producto && id && categories.length > 0) {
    const prodIdNum = Number(id);
    for (const cat of categories) {
      const encontrado = cat.productos?.find((p: any) => p.prod_id === prodIdNum);
      if (encontrado) {
        producto = encontrado;
        break;
      }
    }
  }

  // Spinner mientras resuelve el catálogo si entró por URL directa
  if (loading && !producto) {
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
        bg-vete-surface              /* Superficie clara/oscura según tema */
      `}>
        <div className={`
          /* --- Dimensiones --- */
          w-10                         /* Ancho spinner */
          h-10                         /* Alto spinner */
          border-4                     /* Trazo */
          rounded-full                 /* Circular */

          /* --- Colores --- */
          border-vete-primary          /* Color de marca */
          border-t-transparent        /* Vértice transparente */

          /* --- Animación --- */
          animate-spin                 /* Rotación continua */
        `} />
      </div>
    );
  }

  // <!> Pantalla de fallback si el enlace compartido ya no existe en el catálogo
  if (!producto && !loading) {
    return (
      <div className={`
        /* --- Posición --- */
        flex                         /* Layout flexible */
        flex-col                     /* Columna */
        items-center                 /* Centrado horizontal */
        justify-center               /* Centrado vertical */

        /* --- Dimensiones --- */
        w-full                       /* Ancho completo */
        min-h-screen                 /* Pantalla completa */
        px-6                         /* Padding horizontal */
        gap-4                        /* Separación */

        /* --- Colores --- */
        bg-vete-surface              /* Fondo semántico */
      `}>
        <h2 className={`
          /* --- Colores --- */
          text-vete-text-base          /* Color tipográfico principal */

          /* --- Texto --- */
          text-2xl                     /* Tamaño destacado */
          font-bold                    /* Grosor 700 */
          text-center                  /* Centrado */
        `}>
          Producto no disponible
        </h2>
        
        <p className={`
          /* --- Colores --- */
          text-vete-text-muted         /* Color atenuado */

          /* --- Texto --- */
          text-sm                      /* Tamaño de lectura */
          text-center                  /* Centrado */
          max-w-md                     /* Ancho de lectura controlado */
        `}>
          Lo sentimos, este producto ya no se encuentra en el catálogo o ha sido pausado.
        </p>

        <button
          type="button"
          onClick={() => navigate('/')}
          className={`
            /* --- Posición --- */
            flex                       /* Flexible */
            items-center               /* Centrado */
            justify-center             /* Centrado */

            /* --- Dimensiones --- */
            px-6                       /* Padding horizontal */
            py-3                       /* Padding vertical */
            rounded-2xl                /* Bordes redondeados */

            /* --- Colores --- */
            bg-vete-primary            /* Color de marca */
            text-white                 /* Texto en contraste */
            shadow-md                  /* Elevación */

            /* --- Texto --- */
            text-sm                    /* Tamaño estándar */
            font-bold                  /* Negrita */

            /* --- Animación --- */
            transition-transform       /* Suavizado */
            active:scale-95            /* Feedback al presionar */
          `}
        >
          Volver al Catálogo
        </button>
      </div>
    );
  }

  // <!> Resuelto el error TS: Pasamos onClose que utiliza navigate(-1) para volver a la página previa
  return (
    <ProductoDetallePage
      producto={producto}
      onClose={() => navigate(-1)}
    />
  );
};





//   // Si no hay producto en memoria (ej: recarga de página), vuelve al catálogo con el ancla del producto
//   if (!producto) {
//     return <Navigate to={`/#prod-${id || ''}`} replace />;
//   }
//   // Error: Property 'onClose' is missing in type '{ producto: any; }' but required in type 'ProductoDetalleModalProps'.
// // ProductoDetallePage.tsx(29, 3): 'onClose' is declared here.
//   return <ProductoDetallePage producto={producto} />;






































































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