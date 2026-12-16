/* =============================================================================
   CÓDIGO CORREGIDO Y COMPLETO: apps/web-client/src/components/ProductCard/ProductCardV2.tsx
   ============================================================================= */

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
  onOpenDetail?: (producto: ApiProduct) => void;
}

/**
 * Tarjeta interactiva de catálogo con acordeón expandible y variantes (`ProductCardV2`).
 *
 * @component
 * @param {Props} props - Propiedades del componente.
 * @returns {JSX.Element}
 */
export function ProductCardV2({ producto, onOpenDetail }: Props) {
  const navigate = useNavigate();
  const { config } = useConfig();
  const [isExpanded, setIsExpanded] = useState<boolean>(false);

  const unavailableBadgeText = config?.custom_messages?.product_unavailable_label || 'Agotado';
  const unavailableButtonText = config?.custom_messages?.product_unavailable_btn || 'No disponible';

  const hasVariantes = Boolean(producto.variantes && producto.variantes.length > 0);

  const [selectedVariant, setSelectedVariant] = useState<ProductoVariante | null>(() => {
    if (!hasVariantes) return null;
    if (producto.prod_solo_variantes) return null;

    return (
      producto.variantes.find(
        (v) => v.var_disponible && (v.var_stock > 0 || v.var_permitir_sin_stock || producto.prod_per_sin_stock)
      ) ||
      producto.variantes[0] ||
      null
    );
  });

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

  const precioFinal = useMemo((): number => {
    if (selectedVariant) {
      return selectedVariant.var_precio_venta;
    }
    return producto.prod_precio_venta;
  }, [producto.prod_precio_venta, selectedVariant]);

  const subtotal = precioFinal * cantidad;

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

  const handleOpenDetail = () => {
    if (typeof onOpenDetail === 'function') {
      onOpenDetail(producto);
    } else {
      navigate(`/producto/${producto.prod_id}`, { state: { producto } });
    }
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
      onClick={handleOpenDetail}
      className={`
        /* --- Posición --- */
        relative
        flex
        flex-col
        justify-between

        /* --- Dimensiones --- */
        w-full
        h-full
        min-w-0

        /* --- Colores --- */
        bg-vete-surface
        ${estaSeleccionado 
          ? 'border-2 border-vete-primary shadow-md' 
          : 'border border-vete-border-subtle hover:border-vete-primary/40 shadow-sm'
        }

        /* --- Estilo --- */
        rounded-2xl
        overflow-hidden
        ${!isAvailable ? 'opacity-70 cursor-not-allowed' : 'cursor-pointer'}

        /* --- Animación --- */
        transition-all
        duration-200
        hover:shadow-md
      `}
    >
      {/* BADGE: Subtotal y Cantidad Acumulada */}
      {estaSeleccionado && (
        <div
          className={`
            absolute top-2.5 left-2.5 z-20
            flex items-center gap-1.5
            px-2.5 py-1
            bg-vete-primary text-white shadow-md
            text-xs font-bold rounded-lg
            animate-in fade-in zoom-in-95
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
            absolute top-2.5 right-2.5 z-20
            flex items-center justify-center
            p-1.5 bg-vete-error text-white shadow-md
            rounded-full transition-all active:scale-90 hover:opacity-90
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
          relative flex flex-col items-center justify-center flex-1
          p-4 min-h-[140px] bg-vete-surface
        `}
      >
        <img
          src={producto.imagen_principal_url?.img_url || '/tenant/producto_no_disponible.png'}
          alt={producto.prod_nombre}
          className={`
            w-full h-32 sm:h-40 object-contain
            ${!isAvailable ? 'grayscale-[60%]' : ''}
            transition-all duration-300 hover:scale-105
          `}
        />

        {!isAvailable && (
          <div
            className={`
              absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 z-20
              flex items-center gap-1.5 px-3 py-1.5
              bg-vete-dark/90 text-white border border-vete-border-subtle/30
              text-xs font-black uppercase tracking-wider rounded-xl
            `}
          >
            <AlertCircle size={14} className="text-vete-error" />
            <span>{unavailableBadgeText}</span>
          </div>
        )}

        {producto.subcategorias && producto.subcategorias.length > 0 && (
          <div className="absolute bottom-2 left-2.5 flex items-center gap-1">
            {producto.subcategorias.map((sub) => (
              <div
                key={sub.subc_id}
                title={sub.subc_nombre}
                className="flex items-center justify-center p-1.5 bg-vete-primary/10 text-vete-primary border border-vete-primary/20 rounded-lg"
              >
                {sub.subc_imagen_url ? (
                  <img src={sub.subc_imagen_url} alt={sub.subc_nombre} className="w-3.5 h-3.5 object-contain" />
                ) : (
                  <DynamicIcon name={sub.subc_icono} size={13} className="text-vete-primary" />
                )}
              </div>
            ))}
          </div>
        )}
      </div>

      {/* =====================================================================
         2. CONTENEDOR INFERIOR: Título, Variantes, Precio y CTA
         ===================================================================== */}
      <div
        className={`
          flex flex-col justify-between flex-1
          p-3.5 gap-2 bg-vete-dark/5 border-t border-vete-border-subtle/50
        `}
      >
        <div className="flex flex-col gap-1">
          <h4 className="text-vete-text-base font-bold text-sm sm:text-base leading-snug line-clamp-2">
            {producto.prod_nombre}
          </h4>

          {isExpanded && producto.prod_descripcion && (
            <p className="text-vete-text-muted text-xs leading-relaxed break-words animate-in fade-in duration-200">
              {producto.prod_descripcion}
            </p>
          )}
        </div>

        {hasVariantes && (
          <div onClick={(e) => e.stopPropagation()} className="flex flex-col gap-1.5 pt-0.5">
            <div className="flex flex-wrap items-center gap-1.5">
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
                      flex items-center px-2 py-0.5 gap-1 border text-[10px] font-bold rounded-md outline-none transition-all duration-150 active:scale-95
                      ${isSelected
                        ? 'bg-vete-primary text-white border-vete-primary shadow-sm'
                        : isOptionDisabled
                        ? 'bg-transparent text-vete-text-muted/40 border-vete-border-subtle/30 line-through cursor-not-allowed'
                        : 'bg-vete-surface text-vete-text-base border-vete-border-subtle hover:border-vete-primary/60'
                      }
                    `}
                    title={`${v.var_tipo}: ${v.var_nombre} - $${v.var_precio_venta}`}
                  >
                    <span>{v.var_nombre}</span>
                  </button>
                );
              })}
            </div>

            {selectedVariant?.color && (
              <div className="flex items-center gap-1.5">
                <span
                  style={{ backgroundColor: selectedVariant.color.col_hex }}
                  className="w-3 h-3 border border-white shadow-sm rounded-full"
                />
                <span className="text-vete-text-muted text-[10px] font-medium">
                  {selectedVariant.color.col_nombre}
                </span>
              </div>
            )}
          </div>
        )}

        {/* PRECIO Y ESTADOS */}
        <div className="flex flex-col gap-2 mt-auto w-full">
          <div className="flex items-baseline justify-between">
            {/* <!> PRECIO O ETIQUETA GRATIS */}
            <div className="flex items-baseline gap-1 text-vete-primary font-black text-lg sm:text-xl">
              {Number(precioFinal) > 0 ? (
                <>
                  <span className="text-xs font-bold">$</span>
                  <span>{precioFinal.toLocaleString('es-UY')}</span>
                </>
              ) : (
                <span className="text-xs font-black uppercase tracking-wider px-2 py-0.5 rounded-md bg-vete-primary/10 text-vete-primary">
                  Gratis
                </span>
              )}
            </div>

            {!isAvailable ? (
              <span className="text-vete-error text-[10px] font-bold uppercase tracking-wider">
                {unavailableBadgeText}
              </span>
            ) : isEncargo ? (
              <span className="text-vete-tertiary text-[10px] font-bold uppercase tracking-wider">
                Por Encargo
              </span>
            ) : null}
          </div>

          {/* BOTÓN DE COMPRA */}
          <button
            type="button"
            disabled={!isAvailable || requiresVariantSelection}
            onClick={handleAddToCart}
            className={`
              flex items-center justify-center gap-2 w-full py-2 px-3 text-xs font-bold uppercase tracking-wider rounded-xl outline-none transition-all duration-150
              ${!isAvailable || requiresVariantSelection
                ? 'bg-vete-dark/20 text-vete-text-muted/60 cursor-not-allowed'
                : 'bg-vete-primary text-white hover:bg-vete-primary-hover shadow-sm active:scale-95'
              }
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
          className="flex items-center justify-center w-full pt-1 text-vete-text-muted hover:text-vete-primary outline-none transition-colors"
        >
          {isExpanded ? <ChevronUp size={16} /> : <ChevronDown size={16} />}
        </button>

        {/* BOTÓN WHATSAPP */}
        {isExpanded && (
          <div className="flex flex-col gap-2 pt-2 border-t border-vete-border-subtle/40 animate-in fade-in duration-200">
            <a
              href={whatsappLink}
              target="_blank"
              rel="noopener noreferrer"
              onClick={(e) => e.stopPropagation()}
              className="flex items-center justify-center gap-2 w-full py-2 px-3 bg-vete-tertiary text-white shadow-sm text-xs font-bold rounded-xl transition-all hover:opacity-90"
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