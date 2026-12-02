// apps/web-client/src/components/ProductCard/ProductCardV2.tsx
/**
 * @fileoverview Tarjeta de Producto V2 con Acordeón, Variantes y Control de Disponibilidad
 * 
 * Gestiona el catálogo desacoplándose del conteo numérico estricto de inventario.
 * Evalúa la disponibilidad comercial (activo/pausado), soporta precios absolutos por
 * variante, ventas por encargo y renderizado agnóstico de subcategorías.
 * 
 * @module components/ProductCard/ProductCardV2
 */

import React, { useState, useMemo } from 'react';
import { useNavigate } from 'react-router-dom';
// --- Iconografía Lucide ---
import { ShoppingCart, X, ChevronDown, ChevronUp, AlertCircle, Clock } from 'lucide-react';
// --- Helpers y Contexto ---
import { DynamicIcon } from '../DynamicIcon';
import { usePedidoStore } from '../../context/pedido_context';
import type { ApiProduct, ProductoVariante } from '../../types/product_types';
import { useConfig } from '../../context/tenant_context';

interface Props {
  producto: ApiProduct;
  onOpenDetail?: (producto: ApiProduct) => void; // <!> Declarada como callback opcional
}

/**
 * Tarjeta interactiva de catálogo con acordeón expandible y variantes (`ProductCardV2`).
 *
 * @component
 * @param {Props} props - Propiedades del componente.
 * @returns {JSX.Element}
 */
export function ProductCardV2({ producto, onOpenDetail }: Props) {
  /* ===========================================================================
     1. CONSUMO DEL CONTEXTO Y ENRUTAMIENTO
     =========================================================================== */
  const navigate = useNavigate();
  const { config } = useConfig();
  const [isExpanded, setIsExpanded] = useState<boolean>(false);

  // Mensajes parametrizables desde config.json
  const unavailableBadgeText = config?.custom_messages?.product_unavailable_label || 'Agotado';
  const unavailableButtonText = config?.custom_messages?.product_unavailable_btn || 'No disponible';

  /* ===========================================================================
     2. GESTIÓN DE VARIANTES Y ESTADO INICIAL
     =========================================================================== */
  const hasVariantes = Boolean(producto.variantes && producto.variantes.length > 0);

  const [selectedVariant, setSelectedVariant] = useState<ProductoVariante | null>(() => {
    if (!hasVariantes) return null;
    if (producto.prod_solo_variantes) return null;

    // Busca la primera variante disponible o con permiso de venta por encargo
    return (
      producto.variantes.find(
        (v) => v.var_disponible && (v.var_stock > 0 || v.var_permitir_sin_stock || producto.prod_per_sin_stock)
      ) ||
      producto.variantes[0] ||
      null
    );
  });

  /* ===========================================================================
     3. EVALUACIÓN DE DISPONIBILIDAD Y PEDIDOS POR ENCARGO
     =========================================================================== */
  const { isAvailable, isEncargo } = useMemo(() => {
    if (producto.prod_disponible === false) {
      return { isAvailable: false, isEncargo: false };
    }

    if (selectedVariant) {
      if (!selectedVariant.var_disponible) {
        return { isAvailable: false, isEncargo: false };
      }

      const hasStock = selectedVariant.var_stock > 0;
      const canBackorder = selectedVariant.var_permitir_sin_stock || producto.prod_per_sin_stock;

      if (!hasStock && canBackorder) {
        return { isAvailable: true, isEncargo: true };
      }
      if (!hasStock && !canBackorder) {
        return { isAvailable: false, isEncargo: false };
      }

      return { isAvailable: true, isEncargo: false };
    }

    const hasStock = producto.prod_stock !== null && producto.prod_stock !== undefined ? producto.prod_stock > 0 : true;

    if (!hasStock && producto.prod_per_sin_stock) {
      return { isAvailable: true, isEncargo: true };
    }
    if (!hasStock && !producto.prod_per_sin_stock) {
      return { isAvailable: false, isEncargo: false };
    }

    return { isAvailable: true, isEncargo: false };
  }, [producto.prod_disponible, producto.prod_stock, producto.prod_per_sin_stock, selectedVariant]);

  const requiresVariantSelection = producto.prod_solo_variantes && hasVariantes && !selectedVariant;

  /* ===========================================================================
     4. GESTIÓN DEL STORE GLOBAL (CARRITO)
     =========================================================================== */
  const { pedido, addItem, removeItem } = usePedidoStore() as any;

  const lineaActual = useMemo(() => {
    if (!pedido) return null;
    return pedido.find((item: any) => {
      const matchProd = item.producto?.prod_id === producto.prod_id;
      if (!hasVariantes) return matchProd;
      return matchProd && item.variante_seleccionada?.var_id === selectedVariant?.var_id;
    });
  }, [pedido, producto.prod_id, hasVariantes, selectedVariant]);

  const cantidad = lineaActual?.cantidad || 0;
  const estaSeleccionado = cantidad > 0;

  /* ===========================================================================
     5. CÁLCULO DE PRECIO ABSOLUTO
     =========================================================================== */
  const precioFinal = useMemo((): number => {
    if (selectedVariant) {
      return selectedVariant.var_precio_venta;
    }
    return producto.prod_precio_venta;
  }, [producto.prod_precio_venta, selectedVariant]);

  const subtotal = precioFinal * cantidad;

  /* ===========================================================================
     6. WHATSAPP Y ENLACE SEGURO
     =========================================================================== */
  const rawPhone = config?.contact?.admin_phone || '';
  const countryCode = config?.contact?.whatsapp_country_code || '598';
  const cleanPhone = `${countryCode}${rawPhone.replace(/\D/g, '').replace(/^0/, '')}`;

  const productUrl = typeof window !== 'undefined' 
    ? `${window.location.origin}${window.location.pathname}#prod-${producto.prod_id}`
    : '';

  const variantText = selectedVariant ? ` (Presentación: ${selectedVariant.var_nombre})` : '';
  const encargoNote = isEncargo ? ' [Pedido por Encargo]' : '';
  const whatsappLink = `https://wa.me/${cleanPhone}?text=${encodeURIComponent(
    `¡Hola! Estoy interesado en el producto: *${producto.prod_nombre}*${variantText}${encargoNote}, *$${precioFinal.toLocaleString('es-UY')}*.\n\nVer Producto:\n${productUrl}`
  )}`;























  /* ===========================================================================
     7. HANDLERS DE INTERACCIÓN
     =========================================================================== */
  //  Al hacer clic en la tarjeta navega a la pantalla completa del producto pasando el objeto en el state
  const handleOpenDetail = () => {
    if (typeof onOpenDetail === 'function') {
      onOpenDetail(producto);
    } else {
      navigate(`/producto/${producto.prod_id}`, { state: { producto } });
    }
0
  
  };
    
  


















  const handleAddToCart = (e: React.MouseEvent) => {
    e.stopPropagation();
    if (!isAvailable || requiresVariantSelection) return;

    if (typeof addItem === 'function') {
      addItem(producto, selectedVariant);
    }
  };

  const handleRemoveFromPedido = (e: React.MouseEvent<HTMLButtonElement>) => {
    e.stopPropagation();
    if (typeof removeItem === 'function') {
      removeItem(producto.prod_id, selectedVariant?.var_id);
    }
  };

  const toggleExpand = (e: React.MouseEvent) => {
    e.stopPropagation();
    setIsExpanded((prev) => !prev);
  };

  return (
    <div
      id={`prod-${producto.prod_id}`}
      /*  Clic principal abre la vista detallada */
      onClick={handleOpenDetail}
      className={`
        /* --- Posición --- */
        relative                     /* Contenedor relativo */
        flex                         /* Layout flexible */
        flex-col                     /* Columna vertical */
        justify-between              /* Distribución de bloques */

        /* --- Dimensiones --- */
        w-full                       /* Ancho total */
        h-full                       /* Altura total */
        min-w-0                      /* Previene desborde */

        /* --- Colores --- */
        bg-vete-surface              /* Fondo semántico */
        ${estaSeleccionado 
          ? 'border-2 border-vete-primary shadow-md' 
          : 'border border-vete-border-subtle hover:border-vete-primary/40 shadow-sm'
        }

        /* --- Estilo --- */
        rounded-2xl                  /* Bordes redondeados */
        overflow-hidden              /* Oculta desbordes */
        ${!isAvailable ? 'opacity-70 cursor-not-allowed' : 'cursor-pointer'}

        /* --- Animación --- */
        transition-all               /* Transición fluida */
        duration-200                 /* 200ms */
        hover:shadow-md              /* Elevación en hover */
      `}
    >
      {/* BADGE: Subtotal y Cantidad Acumulada */}
      {estaSeleccionado && (
        <div
          className={`
            /* --- Posición --- */
            absolute                 /* Absoluto superior */
            top-2.5                  /* Top 10px */
            left-2.5                 /* Left 10px */
            z-20                     /* Nivel superior */
            flex                     /* Flexible */
            items-center             /* Centrado vertical */

            /* --- Dimensiones --- */
            gap-1.5                  /* Espacio icono-texto */
            px-2.5                   /* Padding horizontal */
            py-1                     /* Padding vertical */

            /* --- Colores --- */
            bg-vete-primary          /* Fondo de marca */
            text-white               /* Texto blanco */
            shadow-md                /* Elevación */

            /* --- Texto --- */
            text-xs                  /* Tamaño compacto */
            font-bold                /* Grosor 700 */

            /* --- Estilo --- */
            rounded-lg               /* Borde suave */

            /* --- Animación --- */
            animate-in               /* Entrada animada */
            fade-in                  /* Desvanecimiento */
            zoom-in-95               /* Zoom suave */
          `}
        >
          <ShoppingCart size={13} />
          <span>
            {cantidad} u. / ${subtotal.toLocaleString('es-UY')}
          </span>
        </div>
      )}

      {/* BOTÓN CANCELAR / QUITAR (Top Right) */}
      {estaSeleccionado && (
        <button
          type="button"
          onClick={handleRemoveFromPedido}
          title="Quitar del pedido"
          aria-label="Quitar del pedido"
          className={`
            /* --- Posición --- */
            absolute                 /* Absoluto superior */
            top-2.5                  /* Top 10px */
            right-2.5                /* Right 10px */
            z-20                     /* Nivel superior */
            flex                     /* Flexible */
            items-center             /* Centrado */
            justify-center           /* Centrado */

            /* --- Dimensiones --- */
            p-1.5                    /* Padding uniforme */

            /* --- Colores --- */
            bg-vete-error            /* Color semántico error */
            text-white               /* Texto blanco */
            shadow-md                /* Sombra suave */

            /* --- Estilo --- */
            rounded-full             /* Circular */

            /* --- Animación --- */
            transition-all           /* Suavizado */
            active:scale-90          /* Reducción al presionar */
            hover:opacity-90         /* Opacidad */
          `}
        >
          <X size={13} />
        </button>
      )}

      {/* =====================================================================
         1. CONTENEDOR SUPERIOR: Imagen, Badges y Marca de Agotado
         ===================================================================== */}
      <div
        className={`
          /* --- Posición --- */
          relative                   /* Posicionamiento */
          flex                       /* Flexible */
          flex-col                   /* Columna */
          items-center               /* Centrado horizontal */
          justify-center             /* Centrado vertical */
          flex-1                     /* Toma espacio superior */

          /* --- Dimensiones --- */
          p-4                        /* Padding interno */
          min-h-[140px]              /* Altura mínima */

          /* --- Colores --- */
          bg-vete-surface            /* Fondo claro */
        `}
      >
        <img
          src={producto.imagen_principal_url?.img_url || '/tenant/producto_no_disponible.png'}
          alt={producto.prod_nombre}
          className={`
            /* --- Dimensiones --- */
            w-full                   /* Ancho completo */
            h-32                     /* Alto en móvil */
            sm:h-40                  /* Alto en tablet/desktop */

            /* --- Estilo --- */
            object-contain           /* Ajuste proporcional */
            ${!isAvailable ? 'grayscale-[60%]' : ''}

            /* --- Animación --- */
            transition-all           /* Transición */
            duration-300             /* Duración 300ms */
            hover:scale-105          /* Escala ligera */
          `}
        />

        {/* BADGE CENTRAL: No disponible / Agotado */}
        {!isAvailable && (
          <div
            className={`
              /* --- Posición --- */
              absolute               /* Centro de la imagen */
              top-1/2                /* Eje Y */
              left-1/2               /* Eje X */
              -translate-x-1/2       /* Centrado exacto X */
              -translate-y-1/2       /* Centrado exacto Y */
              z-20                   /* Frente */
              flex                   /* Flexible */
              items-center           /* Centrado vertical */
              gap-1.5                /* Separación */

              /* --- Dimensiones --- */
              px-3                   /* Padding horizontal */
              py-1.5                 /* Padding vertical */

              /* --- Colores --- */
              bg-vete-dark/90        /* Fondo oscuro translúcido */
              text-white             /* Texto en contraste */
              border                 /* Borde tenue */
              border-vete-border-subtle/30

              /* --- Texto --- */
              text-xs                /* Letra pequeña */
              font-black             /* Grosor 900 */
              uppercase              /* Mayúsculas */
              tracking-wider         /* Letras espaciadas */

              /* --- Estilo --- */
              rounded-xl             /* Bordes suaves */
            `}
          >
            <AlertCircle size={14} className="text-vete-error" />
            <span>{unavailableBadgeText}</span>
          </div>
        )}

        {/* BADGES DE SUBCATEGORÍA CON ÍCONOS DEL BACKEND */}
        {producto.subcategorias && producto.subcategorias.length > 0 && (
          <div
            className={`
              /* --- Posición --- */
              absolute               /* Inferior de imagen */
              bottom-2               /* Anclado abajo */
              left-2.5               /* Izquierda */
              flex                   /* Flexible */
              items-center           /* Centrado vertical */

              /* --- Dimensiones --- */
              gap-1                  /* Separación badges */
            `}
          >
            {producto.subcategorias.map((sub) => (
              <div
                key={sub.subc_id}
                title={sub.subc_nombre}
                className={`
                  /* --- Posición --- */
                  flex               /* Flexible */
                  items-center       /* Centrado */
                  justify-center     /* Centrado */

                  /* --- Dimensiones --- */
                  p-1.5              /* Padding compacto */

                  /* --- Colores --- */
                  bg-vete-primary/10  /* Tinte con opacidad */
                  text-vete-primary  /* Color primario */
                  border             /* Borde */
                  border-vete-primary/20

                  /* --- Estilo --- */
                  rounded-lg         /* Redondeado suave */
                `}
              >
                {sub.subc_imagen_url ? (
                  <img 
                    src={sub.subc_imagen_url} 
                    alt={sub.subc_nombre} 
                    className="w-3.5 h-3.5 object-contain" 
                  />
                ) : (
                  // <!> creo que tengo que mejorar esto la base de datos acualt me 
                  // trae el icon de imagenes  revias como bakend 
                  <DynamicIcon name={sub.subc_icono} size={13} className="text-vete-primary" />
                )}
              </div>
            ))}
          </div>
        )}
      </div>

      {/* =====================================================================
         2. CONTENEDOR INFERIOR: Título, Detalle Reordenado, Variantes y Precio
         ===================================================================== */}
      <div
        className={`
          /* --- Posición --- */
          flex                       /* Layout flexible */
          flex-col                   /* Disposición en columna */
          justify-between            /* Separación uniforme */
          flex-1                     /* Ocupa el espacio restante */

          /* --- Dimensiones --- */
          p-3.5                      /* Padding perimetral */
          gap-2                      /* Separación armónica */

          /* --- Colores --- */
          bg-vete-dark/5              /* Fondo sutil */
          border-t                   /* Borde superior */
          border-vete-border-subtle/50
        `}
      >
        {/* BLOQUE DE TÍTULO Y DETALLE <!> Reordenado: Detalle justo abajo del nombre en expandido */}
        <div className={`
          /* --- Posición --- */
          flex                       /* Flexible */
          flex-col                   /* Columna */
          gap-1                      /* Espacio entre título y descripción */
        `}>
          <h4
            className={`
              /* --- Colores --- */
              text-vete-text-base    /* Color del texto */

              /* --- Texto --- */
              font-bold              /* Grosor 700 */
              text-sm                /* Tamaño compacto móvil */
              sm:text-base           /* Escalado en tablet */
              leading-snug           /* Altura de línea */
              line-clamp-2           /* Máximo 2 líneas */
            `}
          >
            {producto.prod_nombre}
          </h4>

          {/* <!> DESCRIPCIÓN REORDENADA: Visible únicamente cuando isExpanded es true */}
          {isExpanded && producto.prod_descripcion && (
            <p
              className={`
                /* --- Colores --- */
                text-vete-text-muted  /* Color atenuado */

                /* --- Texto --- */
                text-xs              /* Letra pequeña */
                leading-relaxed      /* Espacio de línea para lectura */
                break-words          /* Salto de línea automático */

                /* --- Animación --- */
                animate-in           /* Entrada animada */
                fade-in              /* Desvanecimiento */
                duration-200         /* Tiempo 200ms */
              `}
            >
              {producto.prod_descripcion}
            </p>
          )}
        </div>

        {/* SELECTOR DE VARIANTES COMPACTO */}
        {hasVariantes && (
          <div
            onClick={(e) => e.stopPropagation()}
            className={`
              /* --- Posición --- */
              flex                   /* Flexible */
              flex-col               /* Columna */

              /* --- Dimensiones --- */
              gap-1.5                /* Espaciado */
              pt-0.5                 /* Padding superior */
            `}
          >
            <div
              className={`
                /* --- Posición --- */
                flex                   /* Flexible */
                flex-wrap              /* Salto de línea */
                items-center           /* Centrado vertical */

                /* --- Dimensiones --- */
                gap-1.5                /* Espacio entre botones */
              `}
            >
              {producto.variantes.map((v) => {
                const isSelected = selectedVariant?.var_id === v.var_id;
                const isOptionDisabled = 
                  !v.var_disponible || 
                  (v.var_stock <= 0 && !v.var_permitir_sin_stock && !producto.prod_per_sin_stock);

                return (
                  <button
                    key={v.var_id}
                    type="button"
                    disabled={isOptionDisabled}
                    onClick={() => setSelectedVariant(v)}
                    className={`
                      /* --- Posición --- */
                      flex                 /* Flexible */
                      items-center         /* Centrado */

                      /* --- Dimensiones --- */
                      px-2                 /* Padding horizontal */
                      py-0.5               /* Padding vertical */
                      gap-1                /* Espaciado */

                      /* --- Colores --- */
                      ${isSelected
                        ? 'bg-vete-primary text-white border-vete-primary shadow-sm'
                        : isOptionDisabled
                        ? 'bg-transparent text-vete-text-muted/40 border-vete-border-subtle/30 line-through cursor-not-allowed'
                        : 'bg-vete-surface text-vete-text-base border-vete-border-subtle hover:border-vete-primary/60'
                      }
                      border

                      /* --- Texto --- */
                      text-[10px]          /* Micro-fuente */
                      font-bold            /* Negrita */

                      /* --- Estilo --- */
                      rounded-md           /* Bordes suaves */
                      outline-none         /* Sin contorno */

                      /* --- Animación --- */
                      transition-all       /* Suavizado */
                      duration-150         /* 150ms */
                      active:scale-95      /* Feedback táctil */
                    `}
                    title={`${v.var_tipo}: ${v.var_nombre} - $${v.var_precio_venta}`}
                  >
                    <span>{v.var_nombre}</span>
                  </button>
                );
              })}
            </div>

            {/* Muestrario de Color */}
            {selectedVariant?.color && (
              <div
                className={`
                  /* --- Posición --- */
                  flex                 /* Flexible */
                  items-center         /* Centrado */

                  /* --- Dimensiones --- */
                  gap-1.5              /* Espaciado */
                `}
              >
                <span
                  style={{ backgroundColor: selectedVariant.color.col_hex }}
                  className={`
                    /* --- Dimensiones --- */
                    w-3                  /* 12px de ancho */
                    h-3                  /* 12px de alto */

                    /* --- Colores --- */
                    border               /* Borde */
                    border-white         /* Borde blanco */
                    shadow-sm            /* Sombra */

                    /* --- Estilo --- */
                    rounded-full         /* Redondo */
                  `}
                />
                <span
                  className={`
                    /* --- Colores --- */
                    text-vete-text-muted /* Color tenue */

                    /* --- Texto --- */
                    text-[10px]          /* Micro-fuente */
                    font-medium          /* Grosor medio */
                  `}
                >
                  {selectedVariant.color.col_nombre}
                </span>
              </div>
            )}
          </div>
        )}

        {/* PRECIO Y BOTÓN DE COMPRA */}
        <div
          className={`
            /* --- Posición --- */
            flex                       /* Flexible */
            flex-col                   /* Columna */
            gap-2                      /* Espacio entre precio y CTA */
            mt-auto                    /* Empuja al pie */
            w-full                     /* Ancho completo */
          `}
        >
          <div
            className={`
              /* --- Posición --- */
              flex                     /* Flexible */
              items-baseline           /* Alineación tipográfica */
              justify-between          /* Extremos */
            `}
          >
            <div className="flex items-baseline gap-1">
              <span
                className={`
                  /* --- Colores --- */
                  text-vete-primary    /* Color de marca */

                  /* --- Texto --- */
                  text-xs              /* Pequeño */
                  font-bold            /* Negrita */
                `}
              >
                $
              </span>
              <span
                className={`
                  /* --- Colores --- */
                  text-vete-primary    /* Color de marca */

                  /* --- Texto --- */
                  text-lg              /* Tamaño estándar */
                  sm:text-xl           /* Escalado tablet */
                  font-black           /* Peso 900 */
                `}
              >
                {precioFinal.toLocaleString('es-UY')}
              </span>
            </div>

            {/* Estados de Disponibilidad */}
            {!isAvailable ? (
              <span
                className={`
                  /* --- Colores --- */
                  text-vete-error      /* Color error */

                  /* --- Texto --- */
                  text-[10px]          /* Micro-fuente */
                  font-bold            /* Negrita */
                  uppercase            /* Mayúsculas */
                  tracking-wider       /* Letras espaciadas */
                `}
              >
                {unavailableBadgeText}
              </span>
            ) : isEncargo ? (
              <span
                className={`
                  /* --- Colores --- */
                  text-vete-tertiary   /* Color de canal */

                  /* --- Texto --- */
                  text-[10px]          /* Micro-fuente */
                  font-bold            /* Negrita */
                  uppercase            /* Mayúsculas */
                  tracking-wider       /* Espaciado */
                `}
              >
                Por Encargo
              </span>
            ) : null}
          </div>

          {/* Botón Comprar / Por Encargo / Agotado */}
          <button
            type="button"
            disabled={!isAvailable || requiresVariantSelection}
            onClick={handleAddToCart}
            className={`
              /* --- Posición --- */
              flex                     /* Flexible */
              items-center             /* Centrado */
              justify-center           /* Centrado */
              gap-2                    /* Espaciado icono-texto */

              /* --- Dimensiones --- */
              w-full                   /* Ancho 100% */
              py-2                     /* Padding vertical */
              px-3                     /* Padding horizontal */

              /* --- Colores --- */
              ${!isAvailable || requiresVariantSelection
                ? 'bg-vete-dark/20 text-vete-text-muted/60 cursor-not-allowed'
                : 'bg-vete-primary text-white hover:bg-vete-primary-hover shadow-sm active:scale-95'
              }

              /* --- Texto --- */
              text-xs                  /* Tamaño compacto */
              font-bold                /* Negrita */
              uppercase                /* Mayúsculas */
              tracking-wider           /* Espaciado */

              /* --- Estilo --- */
              rounded-xl               /* Bordes redondeados */
              outline-none             /* Sin contorno */

              /* --- Animación --- */
              transition-all           /* Transición fluida */
              duration-150             /* 150ms */
            `}
          >
            <span>
              {!isAvailable
                ? unavailableButtonText
                : requiresVariantSelection
                ? 'Elegir opción'
                : isEncargo
                ? 'Pedir por Encargo'
                : 'Comprar'}
            </span>
            {isAvailable && !requiresVariantSelection && (
              isEncargo ? <Clock size={14} className="text-white" /> : <ShoppingCart size={14} className="text-white" />
            )}
          </button>
        </div>

        {/* BOTÓN DESPLEGABLE DEL ACORDEÓN */}
        <button
          type="button"
          onClick={toggleExpand}
          title={isExpanded ? "Ver menos detalles" : "Ver más detalles"}
          className={`
            /* --- Posición --- */
            flex                       /* Flexible */
            items-center               /* Centrado */
            justify-center             /* Centrado */

            /* --- Dimensiones --- */
            w-full                     /* Ancho completo */
            pt-1                       /* Padding superior */

            /* --- Colores --- */
            text-vete-text-muted       /* Color atenuado */
            hover:text-vete-primary    /* Resalta en hover */

            /* --- Estilo --- */
            outline-none               /* Sin outline */

            /* --- Animación --- */
            transition-colors          /* Transición */
          `}
        >
          {isExpanded ? <ChevronUp size={16} /> : <ChevronDown size={16} />}
        </button>

        {/* BOTÓN WHATSAPP (Solo en modo expandido) <!> Oculto cuando está contraída */}
        {isExpanded && (
          <div
            className={`
              /* --- Posición --- */
              flex                     /* Flexible */
              flex-col                 /* Columna */
              gap-2                    /* Espaciado */

              /* --- Dimensiones --- */
              pt-2                     /* Padding superior */

              /* --- Colores --- */
              border-t                 /* Borde superior tenue */
              border-vete-border-subtle/40

              /* --- Animación --- */
              animate-in               /* Entrada animada */
              fade-in                  /* Desvanecimiento */
              duration-200             /* 200ms */
            `}
          >
            <a
              href={whatsappLink}
              target="_blank"
              rel="noopener noreferrer"
              onClick={(e) => e.stopPropagation()}
              className={`
                /* --- Posición --- */
                flex                   /* Flexible */
                items-center           /* Centrado */
                justify-center         /* Centrado */
                gap-2                  /* Espacio icono-texto */

                /* --- Dimensiones --- */
                w-full                 /* Ancho total */
                py-2                   /* Padding vertical */
                px-3                   /* Padding horizontal */

                /* --- Colores --- */
                bg-vete-tertiary       /* Color oficial de WhatsApp */
                text-white             /* Texto blanco */
                shadow-sm              /* Sombra suave */

                /* --- Texto --- */
                text-xs                /* Letra pequeña */
                font-bold              /* Negrita */

                /* --- Estilo --- */
                rounded-xl             /* Bordes redondeados */

                /* --- Animación --- */
                transition-all         /* Transición fluida */
                hover:opacity-90       /* Efecto hover */
              `}
            >
              <span>Consultar por WhatsApp</span>
            </a>
          </div>
        )}
      </div>
    </div>
  );
}

export default ProductCardV2;