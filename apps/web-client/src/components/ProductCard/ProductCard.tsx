/* =============================================================================
   RENDERIZADOR DINÁMICO DE TARJETA DE PRODUCTO (ProductCard)
   ============================================================================= */

import React from 'react';
import { useConfig } from '../../context/tenant_context';
import { ProductCardV1 } from './ProductCardV1';
import { ProductCardV2 } from './ProductCardV2';
import type { ApiProduct } from '../../types/product_types';

/**
 * Propiedades del despachador `ProductCard`.
 * 
 * @interface ProductCardProps
 * @property {ApiProduct} producto - Datos del producto a renderizar.
 * @property {(producto: ApiProduct) => void} [onOpenDetail] - Handler opcional para abrir el modal extendido.
 */
// <!> 1. Agregamos onOpenDetail como opcional al contrato unificado
export interface ProductCardProps {
  producto: ApiProduct;
  onOpenDetail?: (producto: ApiProduct) => void;
}

/**
 * Mapa de variantes disponibles para tarjetas de catálogo.
 * Soporta cualquier variante que cumpla con el contrato ProductCardProps.
 */
const CARD_VARIANTS: Record<string, React.FC<ProductCardProps>> = {
  v1: ProductCardV1 as React.FC<ProductCardProps>,
  v2: ProductCardV2 as React.FC<ProductCardProps>,
};

/**
 * Renderizador dinámico de tarjetas de producto (`ProductCard`).
 * 
 * Despacha reactivamente la variante de diseño configurada en `client_info.json`
 * bajo la clave `ui_variants.product_card` ('v1' o 'v2') sin usar condicionales acoplados.
 *
 * @component
 * @param {ProductCardProps} props - Propiedades del producto y callbacks.
 * @returns {JSX.Element} Variante activa seleccionada por el cliente.
 */
// <!> 2. Recibimos onOpenDetail y lo propagamos a la variante activa
export const ProductCard: React.FC<ProductCardProps> = ({ producto, onOpenDetail }) => {
  const { config } = useConfig();

  /* 1. Lee la variante activa del cliente (ej: 'v1' o 'v2') con fallback a 'v1' */
  const activeVariant = config?.ui_variants?.product_card ?? 'v1';

  /* 2. Obtiene el componente correspondiente del registro */
  const SelectedCard = CARD_VARIANTS[activeVariant] ?? ProductCardV1;

  // <!> 3. Pasamos las props completas hacia abajo
  return <SelectedCard producto={producto} onOpenDetail={onOpenDetail} />;
};

export default ProductCard;