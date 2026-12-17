/* =============================================================================
   INYECCIÓN QUIRÚRGICA: apps/web-client/src/context/tenant_context.tsx
   ============================================================================= */

import React, { createContext, useContext, useState, useEffect } from 'react';
import type { ReactNode } from 'react';
import type { TenantConfig } from '../types/tenant_types';
import { injectDynamicTheme } from '../config/theme_config';

/**
 * Contrato de datos expuesto por el contexto del Tenant.
 * 
 * @interface TenantContextProps
 * @property {TenantConfig | null} config - Datos de configuración del cliente activo.
 * @property {boolean} isLoading - Indicador de carga inicial del archivo JSON.
 * @property {string | null} error - Mensaje de error en caso de fallo de lectura.
 * @property {function} updateConfig - Función para actualizar la configuración.
 */
export interface TenantContextProps {
  config: TenantConfig | null;
  isLoading: boolean;
  error: string | null;
  updateConfig: (newConfig: TenantConfig) => void; 
}

/**
 * Contexto global de inquilino (`TenantContext`).
 * Inicializa los valores por defecto del store corporativo.
 */
export const TenantContext = createContext<TenantContextProps>({
  config: null,
  isLoading: true,
  error: null,
  updateConfig: () => {}, 
});

/**
 * Elimina comentarios simples (//) y multilínea (/* ... *\/) de un string de texto.
 * Permite documentar los archivos JSON de configuración con anotaciones explicativas
 * sin romper el motor de parseo nativo (`JSON.parse`) en tiempo de ejecución.
 * 
 * @param {string} jsonString - Contenido crudo del archivo `client_info.json` que incluye comentarios.
 * @returns {string} String formateado en JSON limpio, listo para ser interpretado por `JSON.parse()`.
 */
const stripJsonComments = (jsonString: string): string => {
  return jsonString.replace(/\\"|"(?:\\"|[^"])*"|(\/\/.*|\/\*[\s\S]*?\*\/)/g, (match, group) => {
    return group ? '' : match;
  });
};

/**
 * Proveedor central de identidad, configuración multi-tenant y SEO en tiempo de ejecución (`TenantProvider`).
 * 
 * 1. Descarga asíncronamente el archivo `client_info.json` inyectado por Docker o scripts locales.
 * 2. Remueve comentarios en memoria mediante `stripJsonComments` para respetar la documentación del JSON.
 * 3. Valida y deserializa la estructura tipada bajo el contrato `TenantConfig`.
 * 4. Inyecta dinámicamente los canales de color RGB en las variables CSS `:root` de Tailwind.
 * 5. Actualiza de manera síncrona el Favicon, Título del Documento y las etiquetas Open Graph (SEO / WhatsApp).
 *
 * @component
 * @param {{ children: ReactNode }} props - Componentes hijos de la aplicación envueltos en el árbol DOM.
 * @returns {JSX.Element} Provider de React con estado de configuración activo o pantalla de carga bloqueante.
 */
export const TenantProvider: React.FC<{ children: ReactNode }> = ({ children }) => {
  const [config, setConfig] = useState<TenantConfig | null>(null);
  const [isLoading, setIsLoading] = useState<boolean>(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const loadTenantConfiguration = async () => {
      try {
        const response = await fetch('/config/client_info.json', { cache: 'no-store' });

        if (!response.ok) {
          throw new Error(`HTTP error al cargar configuración: ${response.status}`);
        }

        /* 1. Lectura del archivo como texto plano (permite conservar comentarios en el JSON) */
        const rawText = await response.text();

        /* 2. Remoción de comentarios con expresión regular */
        const cleanJson = stripJsonComments(rawText);

        /* 3. Parseo de datos hacia el modelo tipado TenantConfig */
        const data: TenantConfig = JSON.parse(cleanJson);

        /* 4. Inyección de tema dinámico en :root (Hex -> RGB) */
        injectDynamicTheme(data.theme);

        /* 5. Actualización de Favicon si está definido */
        if (data.branding?.favicon_url) {
          const favicon = document.querySelector<HTMLLinkElement>("link[rel*='icon']");
          if (favicon) favicon.href = data.branding.favicon_url;
        }

        /* ===================================================================
           6. INYECCIÓN DINÁMICA DE SEO Y OPEN GRAPH (WhatsApp / Redes Sociales)
           =================================================================== */
        const title = `${data.business_name} — ${data.slogan?.highlight || 'Tienda Web'}`;
        const description = data.hero?.description || 'Catálogo online de productos y pedidos directos.';
        const logoUrl = `${window.location.origin}${data.branding?.logo_url || '/tenant/logo.png'}`;
        const primaryColor = data.theme?.primary || '#13492d';

        document.title = title;

        const setMetaTag = (propertyOrName: string, content: string, isProperty: boolean = false) => {
          const attr = isProperty ? 'property' : 'name';
          let element = document.querySelector(`meta[${attr}="${propertyOrName}"]`);
          if (!element) {
            element = document.createElement('meta');
            element.setAttribute(attr, propertyOrName);
            document.head.appendChild(element);
          }
          element.setAttribute('content', content);
        };

        setMetaTag('description', description);
        setMetaTag('theme-color', primaryColor);
        setMetaTag('og:title', title, true);
        setMetaTag('og:description', description, true);
        setMetaTag('og:url', window.location.href, true);
        setMetaTag('og:image', logoUrl, true);
        setMetaTag('twitter:title', title);
        setMetaTag('twitter:description', description);
        setMetaTag('twitter:image', logoUrl);
        /* =================================================================== */

        setConfig(data);
      } catch (err) {
        const errorMessage = err instanceof Error ? err.message : 'Error al cargar configuración';
        console.error('CRITICAL: Fallo en TenantProvider:', errorMessage);
        setError(errorMessage);
      } finally {
        setIsLoading(false);
      }
    };

    loadTenantConfiguration();
  }, []);
  
  /* Función para actualizar la configuración y reinyectar colores en vivo */
  const updateConfig = (newConfig: TenantConfig) => {
    injectDynamicTheme(newConfig.theme);
    setConfig({ ...newConfig });
  };

  /* Vista de carga inicial bloqueante para evitar parpadeos de color */
  if (isLoading) {
    return (
      <div className={`
        /* --- Posición --- */
        flex                         /* Layout flexible */
        items-center                 /* Centrado vertical */
        justify-center               /* Centrado horizontal */

        /* --- Dimensiones --- */
        w-screen                     /* Ancho total de pantalla */
        h-screen                     /* Altura total de pantalla */

        /* --- Colores --- */
        bg-[#121212]                 /* Fondo neutro de arranque */
        text-white                   /* Color de texto */

        /* --- Texto --- */
        text-sm                      /* Tamaño de fuente pequeño */
        font-medium                  /* Grosor medio */

        /* --- Animación --- */
        animate-pulse                /* Animación de pulso suave */
      `}>
        <span>Cargando configuración...</span>
      </div>
    );
  }

  return (
    <TenantContext.Provider value={{ config, isLoading, error, updateConfig }}>
      {children}
    </TenantContext.Provider>
  );
};

/**
 * Hook personalizado de consumo de configuración corporativa (`useConfig`).
 * Permite acceder a los tokens del tenant, datos de contacto, pasarelas y feature flags.
 * 
 * @returns {TenantContextProps} Objeto con la configuración activa, estado de carga y posibles errores.
 * @throws {Error} Si se consume fuera del alcance de un componente envuelto por `TenantProvider`.
 */
export const useConfig = (): TenantContextProps => {
  const context = useContext(TenantContext);

  if (!context) {
    throw new Error('useConfig debe ser utilizado dentro de un TenantProvider');
  }

  return context;
};