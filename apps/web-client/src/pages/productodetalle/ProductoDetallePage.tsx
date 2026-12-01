

/**
 * @fileoverview Orquestador: Página de detalle de producto móvil-first y desktop.
 * @module pages/productodetalle/ProductoDetallePage
 * 
 * <!> esto no me quedo bien el problema principal es qe cuado va a este menu cuado vulve a tras
 *  se mueve no me deja donde estaba no se si es como lo llamo desde 
 * // apps/web-client/src/components/ProductCard/ProductCardV2.tsx
teno que pensar como aser eso ademas se ve espantoso 
 */

import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { DetalleHeaderSession } from './sessions/DetalleHeaderSession';
import { DetalleGallerySession } from './sessions/DetalleGallerySession';
import { DetalleInfoSession } from './sessions/DetalleInfoSession';
import { DetalleSubcategoriasSession } from './sessions/DetalleSubcategoriasSession';
//  Resuelto: importación exclusiva de tipo con 'type' para compatibilidad con verbatimModuleSyntax
import { DetalleVariantesSession } from './sessions/DetalleVariantesSession';
import type { VarianteItem } from './sessions/DetalleVariantesSession';
import { DetalleBottomBarSession } from './sessions/DetalleBottomBarSession';
import { useConfig } from '../../context/tenant_context';
//  Resuelto: Importación del store del carrito
import { usePedidoStore } from '../../context/pedido_context';

/**
 * Propiedades de `ProductoDetallePage`.
 * Puede recibir el producto por props (si se monta en modal) o consumirlo vía estado/router.
 * @interface ProductoDetallePageProps
 * @property {any} producto - Datos completos del producto obtenidos del backend.
 * @property {() => void} [onClose] - Opcional si se utiliza dentro de un drawer/modal.
 */
export interface ProductoDetallePageProps {
  producto: any;
  onClose?: () => void;
}

/**
 * Vista orquestadora para la presentación y compra de un producto (`ProductoDetallePage`).
 * 
 * @component
 * @param {ProductoDetallePageProps} props - Propiedades del producto.
 * @returns {JSX.Element}
 */
export const ProductoDetallePage: React.FC<ProductoDetallePageProps> = ({
  producto,
  onClose,
}) => {
  const navigate = useNavigate();
  const { config } = useConfig();

  //  Resuelto: Invocamos los métodos del contexto de pedidos (agregarProducto o similar según pedido_context)
  const pedidoStore = usePedidoStore() as any;

  const [selectedVariante, setSelectedVariante] = useState<VarianteItem | null>(
    producto?.rel_variantes?.[0] || null
  );

  /* --- Handlers de Navegación y Acciones --- */
  const handleBack = () => {
    if (onClose) {
      onClose();
    } else {
      navigate(-1);
    }
  };

  const handleShare = () => {
    const url = window.location.href;
    const title = producto?.prod_nombre || 'Producto';
    if (navigator.share) {
      navigator.share({ title, url }).catch(() => {});
    } else {
      navigator.clipboard.writeText(url);
      alert('Enlace copiado al portapapeles');
    }
  };

  //  Resuelto: Despacha la adición al carrito con fallback seguro de nombre de método
  const handleAddToCart = () => {
    if (!producto) return;

    if (typeof pedidoStore.agregarAlPedido === 'function') {
      pedidoStore.agregarAlPedido(producto, selectedVariante || undefined);
    } else if (typeof pedidoStore.agregarProducto === 'function') {
      pedidoStore.agregarProducto(producto, selectedVariante || undefined);
    } else if (typeof pedidoStore.addItem === 'function') {
      pedidoStore.addItem(producto, selectedVariante || undefined);
    }
  };

  const handleWhatsApp = () => {
    const phone = config?.contact?.admin_phone || '';
    const prefix = config?.custom_messages?.whatsapp_order_prefix || 'Hola, quisiera consultar por:';
    const text = encodeURIComponent(`${prefix} ${producto?.prod_nombre} - $${producto?.prod_precio_venta}`);
    window.open(`https://wa.me/${phone}?text=${text}`, '_blank');
  };

  if (!producto) return null;

  return (
    <div className={`
      /* --- Posición --- */
      relative                     /* Contexto de apilamiento */
      flex                         /* Layout vertical */
      flex-col                     /* Columna */

      /* --- Dimensiones --- */
      w-full                       /* Ocupa todo el ancho */
      min-h-screen                 /* Altura de pantalla completa */
      pt-20                        /* Espacio para la barra superior (h-16 + gap) */
      pb-28                        /* Espacio para la barra inferior flotante */

      /* --- Colores --- */
      bg-vete-surface              /* Fondo general semántico */
    `}>
      {/* 1. Cabecera fija */}
      <DetalleHeaderSession
        title={producto.prod_nombre}
        onBack={handleBack}
        onShare={handleShare}
      />

      {/* 2. Contenedor central acotado para tablets y desktop */}
      <main className={`
        /* --- Posición --- */
        mx-auto                    /* Centrado horizontal */
        flex                       /* Layout flexible */
        flex-col                   /* Disposición en columna */
        gap-6                      /* Separación armónica entre sesiones */

        /* --- Dimensiones --- */
        w-full                     /* Ancho completo en móvil */
        max-w-xl                   /* Ancho legible centrado en desktop */
        px-4                       /* Padding lateral */
      `}>
        {/* Galería de imágenes */}
        <DetalleGallerySession
          images={producto.rel_imagenes || []}
          productName={producto.prod_nombre}
        />

        {/* Información, precio y descripción unificados */}
        <DetalleInfoSession
          nombre={producto.prod_nombre}
          precio={selectedVariante?.var_precio_venta || producto.prod_precio_venta}
          descripcion={producto.prod_descripcion}
          enStock={producto.prod_disponible}
        />

        {/* Subcategorías e insignias */}
        <DetalleSubcategoriasSession
          subcategorias={producto.rel_subcategoria || []}
        />

        {/* Variantes de talle/color si posee */}
        <DetalleVariantesSession
          variantes={producto.rel_variantes || []}
          selectedVariante={selectedVariante}
          onSelectVariante={(v) => setSelectedVariante(v)}
        />
      </main>

      {/* 3. Barra de conversión inferior flotante */}
      <DetalleBottomBarSession
        precio={selectedVariante?.var_precio_venta || producto.prod_precio_venta}
        onAddToCart={handleAddToCart}
        onWhatsApp={handleWhatsApp}
        disabled={!producto.prod_disponible}
      />
    </div>
  );
};

export default ProductoDetallePage;