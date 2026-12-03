/* =============================================================================
   ENRUTADOR PRINCIPAL Y JERARQUÍA DE CONTEXTOS (App.tsx)
   ============================================================================= */

import React from 'react';
import { BrowserRouter, Routes, Route, Navigate, useLocation, useParams, useNavigate } from 'react-router-dom';
import { TenantProvider, useConfig } from './context/tenant_context';
import { PedidoProvider } from './context/pedido_context';

/* --- Páginas Principales --- */
import MaintenancePage from './pages/maintenance/MaintenancePage';
import LandingPage from './pages/landing/LlandingPage';
import { ProductoDetallePage } from './pages/productodetalle/ProductoDetallePage';

/* --- Herramienta de Desarrollo --- */
import { TenantStudioDrawer } from './components/studio/TenantStudioDrawer';

/* --- Hooks de Negocio --- */
import { useProducts } from './hooks/useProducts';

/* =============================================================================
   SUB-COMPONENTE: ADAPTADOR DE RUTA PARA ENLACES COMPARTIDOS (/producto/:id)
   ============================================================================= */
/**
 * Adaptador de ruta para enlaces directos compartidos (`ProductoDetalleWrapper`).
 * 
 * Cuando un cliente entra directamente a `/producto/:id` (desde WhatsApp, Instagram o QR),
 * este componente renderiza la Landing Page completa de fondo y monta el modal flotante
 * encima. Al presionar la 'X', simplemente cierra el modal y sitúa al usuario en el
 * catálogo sin recargar la web.
 *
 * @component
 * @returns {JSX.Element} Landing con modal superpuesto o feedback de producto no encontrado.
 */
const ProductoDetalleWrapper: React.FC = () => {
  const location = useLocation();
  const navigate = useNavigate();
  const { id } = useParams<{ id: string }>();
  const { categories, loading } = useProducts();

  /* 1. Intenta obtener el producto desde el state de React Router */
  let producto = location.state?.producto;

  /* 2. Si entró por enlace directo (state vacío), busca el producto en el catálogo por ID */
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

  /**
   * Cierre inteligente del modal:
   * Al cerrar, redirige a la Landing Page en la posición del producto ('/#prod-ID')
   * usando 'replace: true' para que no quede en un bucle en el historial del navegador.
   */
  const handleClose = () => {
    navigate(`/#prod-${id || ''}`, { replace: true });
  };

  /* 3. Mientras carga el catálogo si se ingresó por URL directa */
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
        bg-vete-surface              /* Fondo semántico del tema activo */
      `}>
        <div className={`
          /* --- Dimensiones --- */
          w-10                         /* Ancho del spinner */
          h-10                         /* Alto del spinner */
          border-4                     /* Trazo */
          rounded-full                 /* Circular */

          /* --- Colores --- */
          border-vete-primary          /* Color primario institucional */
          border-t-transparent        /* Vértice transparente */

          /* --- Animación --- */
          animate-spin                 /* Giro continuo */
        `} />
      </div>
    );
  }

  /* 4. Si terminó de cargar y el producto no existe o fue deshabilitado */
  if (!producto && !loading) {
    return (
      <div className={`
        /* --- Posición --- */
        flex                         /* Layout flexible */
        flex-col                     /* Columna vertical */
        items-center                 /* Centrado horizontal */
        justify-center               /* Centrado vertical */

        /* --- Dimensiones --- */
        w-full                       /* Ancho completo */
        min-h-screen                 /* Pantalla completa */
        px-6                         /* Padding lateral */
        gap-4                        /* Separación entre elementos */

        /* --- Colores --- */
        bg-vete-surface              /* Fondo semántico */
      `}>
        <h2 className={`
          /* --- Colores --- */
          text-vete-text-base          /* Color tipográfico principal */

          /* --- Texto --- */
          text-2xl                     /* Tamaño destacado */
          font-bold                    /* Grosor 700 */
        `}>
          Producto no disponible
        </h2>

        <p className={`
          /* --- Colores --- */
          text-vete-text-muted         /* Color atenuado institucional */

          /* --- Texto --- */
          text-sm                      /* Tamaño estándar */
          text-center                  /* Texto centrado */
          max-w-md                     /* Ancho de lectura controlado */
        `}>
          Lo sentimos, este producto ya no se encuentra en el catálogo o ha sido pausado.
        </p>

        <button
          type="button"
          onClick={() => navigate('/', { replace: true })}
          className={`
            /* --- Posición --- */
            flex                       /* Layout flexible */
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
            text-sm                    /* Tamaño legible */
            font-bold                  /* Negrita */

            /* --- Animación --- */
            transition-transform       /* Suavizado */
            active:scale-95            /* Feedback al presionar */
          `}
        >
          Ir al Catálogo
        </button>
      </div>
    );
  }

  /* 5. Arquitectura Overlay: Renderiza la Landing de fondo con el Modal superpuesto */
  return (
    <>
      <LandingPage />
      <ProductoDetallePage
        producto={producto}
        onClose={handleClose}
      />
    </>
  );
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

        {/* 2. Ruta de Detalle Extendido (Enlaces Compartidos) */}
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