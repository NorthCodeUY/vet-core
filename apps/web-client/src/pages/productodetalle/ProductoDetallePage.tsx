

// apps/web-client/src/pages/productodetalle/ProductoDetallePage.tsx

/**
 * @fileoverview Modal / Bottom Sheet: Visualizador flotante de detalle de producto con galería interactiva.
 * 
 * Gestiona la visualización inmersiva de producto sobre la Landing Page sin alterar el scroll
 * ni reiniciar el eclearstado del catálogo. Soporta selección de variantes, control de inventario
 * y checkout directo vía carrito global o WhatsApp.
 * 
 * @module pages/productodetalle/ProductoDetallePage
 */

//  Importar createPortal desde react-dom
import { createPortal } from 'react-dom';


//  1. Agregado useMemo en las importaciones de React
import React, { useState, useEffect, useMemo } from 'react';
// --- Iconografía Lucide ---
import { X, Share2 } from 'lucide-react';
// --- Sub-sesiones Modulares ---
import { DetalleGallerySession } from './sessions/DetalleGallerySession';
import { DetalleInfoSession } from './sessions/DetalleInfoSession';
import { DetalleSubcategoriasSession } from './sessions/DetalleSubcategoriasSession';
import { DetalleVariantesSession } from './sessions/DetalleVariantesSession';
import type { VarianteItem } from './sessions/DetalleVariantesSession';
import { DetalleBottomBarSession } from './sessions/DetalleBottomBarSession';
// --- Contextos Globales de SaaS ---
import { useConfig } from '../../context/tenant_context';
import { usePedidoStore } from '../../context/pedido_context';

// Importación del contrato estricto de productos
import type { ApiProduct } from '../../types/product_types';

/**
 * Propiedades del componente Modal `ProductoDetallePage`.
 * 
 * @interface ProductoDetalleModalProps
 * @property {ApiProduct | null} producto - Contrato de datos del producto activo tipado con ApiProduct.
 * @property {() => void} onClose - Despachador de cierre del modal disparado por botón 'X', tecla Escape o clic en el backdrop.
 */
export interface ProductoDetalleModalProps {
  producto: ApiProduct | null;
  onClose: () => void;
}

/**
 * Modal flotante de inspección y compra de producto (`ProductoDetallePage`).
 *
 * @component
 * @param {ProductoDetalleModalProps} props - Propiedades de control y datos del producto.
 * @returns {JSX.Element | null}
 */
export const ProductoDetallePage: React.FC<ProductoDetalleModalProps> = ({
  producto,
  onClose,
}) => {
  /* ===========================================================================
     1. CONSUMO DE CONTEXTOS GLOBALES
     =========================================================================== */
  const { config } = useConfig();
  const pedidoStore = usePedidoStore() as any;

  /* ===========================================================================
     2. ESTADO LOCAL: VARIANTE ACTIVA (Talle, Presentación, Color)
     =========================================================================== */
  const [selectedVariante, setSelectedVariante] = useState<VarianteItem | null>(null);

  /**
   * Sincroniza la primera variante activa disponible cada vez que cambia el producto inspeccionado.
   */
  //  2. Resuelto: Acceso seguro a variantes de ApiProduct con fallback a rel_variantes
  useEffect(() => {
    const listadoVariantes = producto?.variantes || (producto as any)?.rel_variantes;

    if (listadoVariantes && listadoVariantes.length > 0) {
      const defaultVar = listadoVariantes.find(
        (v: any) => v.var_disponible && (v.var_stock > 0 || v.var_permitir_sin_stock)
      ) || listadoVariantes[0];

      setSelectedVariante(defaultVar);
    } else {
      setSelectedVariante(null);
    }
  }, [producto]);

  /* ===========================================================================
     3. EFECTO: BLOQUEO DE SCROLL EN EL BODY Y ACCESIBILIDAD (Escape)
     =========================================================================== */
  useEffect(() => {
    if (!producto) return;

    // 1. Bloquea el scroll del fondo (Landing Page) para evitar movimientos involuntarios
    const originalOverflow = document.body.style.overflow;
    document.body.style.overflow = 'hidden';

    // 2. Escucha la tecla Escape para cerrar el modal por teclado
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', handleKeyDown);

    // 3. Limpieza al desmontar: Restaura el scroll previo exactamente donde estaba el usuario
    return () => {
      document.body.style.overflow = originalOverflow;
      window.removeEventListener('keydown', handleKeyDown);
    };
  }, [producto, onClose]);

  /* ===========================================================================
     4. UNIFICACIÓN DE IMÁGENES (Principal + Secundarias)
     =========================================================================== */
  const galleryImages = useMemo(() => {
    if (!producto) return [];

    const lista: Array<{ img_id?: number; img_url: string; img_principal?: boolean }> = [];

    // 1. Inyecta la imagen principal al inicio si existe
    if (producto.imagen_principal_url?.img_url) {
      lista.push({
        img_id: producto.imagen_principal_url.img_id || 0,
        img_url: producto.imagen_principal_url.img_url,
        img_principal: true,
      });
    }

    // 2. Extrae las imágenes secundarias (desde imagenes_secundarias_url o rel_imagenes)
    const secundarias = (producto as any).imagenes_secundarias_url || (producto as any).rel_imagenes || [];

    secundarias.forEach((img: any, idx: number) => {
      const url = typeof img === 'string' ? img : img?.img_url;
      // Evita duplicar la imagen principal si ya fue agregada
      if (url && url !== producto.imagen_principal_url?.img_url) {
        lista.push({
          img_id: img?.img_id || idx + 1,
          img_url: url,
          img_principal: false,
        });
      }
    });

    return lista;
  }, [producto]);

  // Si no hay producto seleccionado, no renderiza nada en el DOM
  if (!producto) return null;





  /* ===========================================================================
     5. HANDLERS DE NEGOCIO Y CONVERSIÓN
     =========================================================================== */

  //   const url = `${window.location.origin}${window.location.pathname}#prod-${producto.prod_id}`;
  //   const title = producto.prod_nombre || 'Producto';
  //   if (navigator.share) {
  //     navigator.share({ title, url }).catch(() => {});
  //   } else {
  //     navigator.clipboard.writeText(url);
  //     alert('Enlace del producto copiado al portapapeles');
  //   }
  // };



  const handleShare = () => {
    const url = `${window.location.origin}/producto/${producto.prod_id}`;
    const title = producto.prod_nombre || 'Producto';

    if (navigator.share) {
      navigator.share({
        title: title,
        text: `Mira ${producto.prod_nombre} en nuestro catálogo:`,
        url: url,
      }).catch(() => {});
    } else {
      navigator.clipboard.writeText(url);
      alert('Enlace del producto copiado al portapapeles');
    }
  };

  
  




  const handleAddToCart = (cantidad: number = 1) => {
    if (!producto) return;

    // Ejecuta la adición tantas veces como unidades haya seleccionado el usuario
    for (let i = 0; i < cantidad; i++) {
      if (typeof pedidoStore.addItem === 'function') {
        pedidoStore.addItem(producto, selectedVariante || undefined);
      } else if (typeof pedidoStore.agregarAlPedido === 'function') {
        pedidoStore.agregarAlPedido(producto, selectedVariante || undefined);
      }
    }
  };


  // const handleAddToCart = () => {
  //   if (!producto) return;

  //   if (typeof pedidoStore.addItem === 'function') {
  //     pedidoStore.addItem(producto, selectedVariante || undefined);
  //   } else if (typeof pedidoStore.agregarAlPedido === 'function') {
  //     pedidoStore.agregarAlPedido(producto, selectedVariante || undefined);
  //   } else if (typeof pedidoStore.agregarProducto === 'function') {
  //     pedidoStore.agregarProducto(producto, selectedVariante || undefined);
  //   }
  // };






  //  2. handleWhatsApp ahora incluye el enlace canónico directo al producto
  const handleWhatsApp = () => {
    const rawPhone = config?.contact?.admin_phone || '';
    const countryCode = config?.contact?.whatsapp_country_code || '598';
    const cleanPhone = `${countryCode}${rawPhone.replace(/\D/g, '').replace(/^0/, '')}`;
    const prefix = config?.custom_messages?.whatsapp_order_prefix || 'Hola, quisiera consultar por:';
    
    const variantInfo = selectedVariante ? ` (Opción: ${selectedVariante.var_nombre})` : '';
    const currentPrice = selectedVariante?.var_precio_venta || producto.prod_precio_venta;
    const productUrl = `${window.location.origin}/producto/${producto.prod_id}`;

    const text = encodeURIComponent(
      `${prefix} *${producto.prod_nombre}*${variantInfo} - *$${currentPrice.toLocaleString('es-UY')}*\n\nVer en la tienda:\n${productUrl}`
    );
    window.open(`https://wa.me/${cleanPhone}?text=${text}`, '_blank');
  };














  // const handleWhatsApp = () => {
  //   const rawPhone = config?.contact?.admin_phone || '';
  //   const countryCode = config?.contact?.whatsapp_country_code || '598';
  //   const cleanPhone = `${countryCode}${rawPhone.replace(/\D/g, '').replace(/^0/, '')}`;
  //   const prefix = config?.custom_messages?.whatsapp_order_prefix || 'Hola, quisiera consultar por:';
    
  //   const variantInfo = selectedVariante ? ` (Opción: ${selectedVariante.var_nombre})` : '';
  //   const currentPrice = selectedVariante?.var_precio_venta || producto.prod_precio_venta;

  //   const text = encodeURIComponent(
  //     `${prefix} *${producto.prod_nombre}*${variantInfo} - *$${currentPrice.toLocaleString('es-UY')}*`
  //   );
  //   window.open(`https://wa.me/${cleanPhone}?text=${text}`, '_blank');
  // };

  /* ===========================================================================
     6. RENDERIZADO DEL MODAL (OVERLAY PATTERN)
     =========================================================================== */
  return createPortal(
    <div
      role="dialog"
      aria-modal="true"
      onClick={onClose}
      className={`
        /* --- Posición --- */
        fixed                        /* Fijo sobre toda la ventana gráfica */
        inset-0                      /* Cubre toda el área útil */
        z-[200]                      /* Nivel de apilamiento superior */
        flex                         /* Layout flexible */
        items-end                    /* En móvil: fijado a la base como Bottom Sheet */
        sm:items-center              /* En tablet/desktop: centrado vertical */
        justify-center               /* Centrado horizontal */

        /* --- Colores --- */
        bg-black/60                  /* Capa oscura semitransparente para aislar contenido */
        backdrop-blur-sm             /* Desenfoque sutil del fondo */

        /* --- Animación --- */
        animate-in                   /* Entrada fluida */
        fade-in                      /* Desvanecimiento progresivo */
        duration-200                 /* 200 milisegundos */
      `}
    >
      {/* Contenedor Interior del Modal */}
      <div
        onClick={(e) => e.stopPropagation()}
        className={`
          /* --- Posición --- */
          relative                   /* Contexto relativo para botones de cabecera */
          flex                       /* Layout flexible */
          flex-col                   /* Disposición en columna */
          overflow-hidden            /* Oculta desbordes para respetar bordes redondeados */

          /* --- Dimensiones --- */
          w-full                     /* Ocupa el 100% en pantallas móviles */
          max-w-lg                   /* Ancho acotado y ergonómico en escritorios (512px) */
          max-h-[92vh]               /* Altura máxima para permitir visibilidad de cierre */
          rounded-t-[28px]           /* Curvatura superior moderna en mobile */
          sm:rounded-3xl             /* Curvatura en las 4 esquinas en desktop */

          /* --- Colores --- */
          bg-vete-surface            /* Fondo base del sistema de temas <!> supongo que este*/ 
          border                     /* Habilita borde perimetral */
          border-vete-border-subtle/50 /* Borde sutil institucional */
          shadow-2xl                 /* Sombra profunda para destacar elevación */

          /* --- Animación --- */
          animate-in                 /* Animación de apertura */
          slide-in-from-bottom-8     /* Desplazamiento vertical desde abajo */
          duration-300               /* Transición de 300ms */
        `}
      >
        {/* Cabecera del Modal */}
        <div className={`
          /* --- Posición --- */
          sticky                     /* Fijado en el tope interior */
          top-0                      /* Anclado arriba */
          z-20                       /* Nivel superior sobre el contenido */
          flex                       /* Layout flexible */
          items-center               /* Centrado vertical */
          justify-between            /* Distribución a los extremos */

          /* --- Dimensiones --- */
          px-4                       /* Espaciado horizontal */
          py-3                       /* Espaciado vertical táctil */

          /* --- Colores --- */
          bg-vete-surface            /* Fondo opaco del tema */
          border-b                   /* Línea divisoria */
          border-vete-border-subtle/30 /* Separador tenue */
        `}>
          {/* Botón Compartir */}
          <button
            type="button"
            onClick={handleShare}
            aria-label="Compartir este producto"
            className={`
              /* --- Posición --- */
              flex                   /* Flexible */
              items-center           /* Centrado vertical */
              justify-center         /* Centrado horizontal */

              /* --- Dimensiones --- */
              w-10                   /* Ancho táctil cómodo */
              h-10                   /* Alto táctil cómodo */
              rounded-full           /* Forma circular */

              /* --- Colores --- */
              bg-vete-soft           /* Fondo semántico suave <!> este creo que tengo que cambiarlo yo lo veo negro  */
              text-white             /* Color del icono adaptado al contraste <!> es aca que tengo que cambair a un balndo temporalmete voy a poner blanco pero tendria que pensar en mejorar la paleta de colores */

              /* --- Animación --- */
              transition-transform   /* Suavizado */
              active:scale-95        /* Feedback al pulsar */
            `}
          >
            <Share2 size={18} />
          </button>

          {/* Tirador decorativo central para gestos táctiles */}
          <div className={`
            /* --- Dimensiones --- */
            w-12                     /* Ancho de la pastilla */
            h-1.5                    /* Grosor del indicador */
            rounded-full             /* Bordes circulares */

            /* --- Colores --- */
            bg-vete-border-subtle    /* Gris institucional de soporte */
          `} />

          {/* Botón Cerrar (X) */}
          <button
            type="button"
            onClick={onClose}
            aria-label="Cerrar detalle"
            className={`
              /* --- Posición --- */
              flex                   /* Flexible */
              items-center           /* Centrado vertical */
              justify-center         /* Centrado horizontal */

              /* --- Dimensiones --- */
              w-10                   /* Ancho táctil cómodo */
              h-10                   /* Alto táctil cómodo */
              rounded-full           /* Forma circular */

              /* --- Colores --- */
              bg-vete-soft           /* Fondo semántico suave <!> Esto tengo que cambiarlo para que no quede en negor*/
              text-white    /* Color del icono adaptado al contraste  <!> aca lo mismo tengo que vicularlo a la paleta de colores cuado la arregle */

              /* --- Animación --- */
              transition-transform   /* Suavizado */
              active:scale-95        /* Feedback al pulsar */
            `}
          >
            <X size={20} />
          </button>
        </div>

        {/* ===================================================================
           CUERPO PRINCIPAL DEL PRODUCTO (Scroll vertical fluido)
           =================================================================== */}
        <div className={`
          /* --- Posición --- */
          flex                       /* Layout flexible */
          flex-col                   /* Disposición en columna */
          gap-6                      /* Separación uniforme entre sesiones */
          overflow-y-auto            /* Habilita scroll vertical cuando el contenido supera la pantalla */

          /* --- Dimensiones --- */
          p-4                        /* Padding perimetral */
          pb-24                      /* Espacio de reserva inferior para no tapar contenido */
        
        
          /* --- Estilo  Oculta la scrollbar gris antiestética --- */
          [scrollbar-width:none]     /* Firefox */
          [&::-webkit-scrollbar]:hidden /* Chrome, Safari, Edge */        
        
        `}>
          {/* 1. Galería interactiva con miniaturas unificadas */}
          <DetalleGallerySession
            images={galleryImages}
            productName={producto.prod_nombre}
          />

          {/*  2. Bloque unificado: Título, Precio y Descripción con fallback para evitar null */}
          <DetalleInfoSession
            nombre={producto.prod_nombre}
            precio={selectedVariante?.var_precio_venta || producto.prod_precio_venta}
            descripcion={producto.prod_descripcion || undefined}
            enStock={producto.prod_disponible}
          />

          {/* 3. Subcategorías e insignias */}
          <DetalleSubcategoriasSession
            subcategorias={producto.subcategorias || (producto as any).rel_subcategoria || []}
          />

          {/*  4. Variantes de talle o presentación usando variantes del contrato */}
          <DetalleVariantesSession
            variantes={producto.variantes || (producto as any).rel_variantes || []}
            selectedVariante={selectedVariante}
            onSelectVariante={(v) => setSelectedVariante(v)}
          />
        </div>




        {/* Barra Flotante Elevada (Despegada de la base) */}
        <div className={`
          /* --- Posición --- */
          sticky                     /* Fijada sobre el scroll */
          bottom-2                   /* <!> Despegada del borde inferior */
          sm:bottom-3                /* Mayor despegue en pantallas grandes */
          z-20                       /* Por encima del contenido */
          flex                       /* Flexible */
          items-center               /* Centrado */

          /* --- Dimensiones --- */
          w-full                     /* Ocupa todo el ancho */
          px-2.5                     /* Margen horizontal para efecto flotante */
          sm:px-4
        `}>
          <DetalleBottomBarSession
            precio={selectedVariante?.var_precio_venta || producto.prod_precio_venta}
            onAddToCart={handleAddToCart}
            onWhatsApp={handleWhatsApp}
            disabled={!producto.prod_disponible}
            maxStock={selectedVariante?.var_stock ?? producto.prod_stock ?? undefined}
          />
        </div>

















      </div>
    </div>,
    document.body
  );
};

export default ProductoDetallePage;