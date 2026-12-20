/* =============================================================================
   SECCIÓN DE CATÁLOGO Y BÚSQUEDA DE PRODUCTOS (ProductsSession)
   ============================================================================= */

import React from 'react';
import { Search, Loader2 } from 'lucide-react';
import { CategoryGroupCard } from '../../../components/CategoryGroupCard';
import { ProductCard } from '../../../components/ProductCard/ProductCard';
import { useConfig } from '../../../context/tenant_context';
import { useProducts } from '../../../hooks/useProducts';

export interface ProductsSessionProps {
  bgColor?: string;
  onOpenProduct?: (producto: any) => void; // <!> Prop para propagar hacia arriba el producto seleccionado
}

export const ProductsSession: React.FC<ProductsSessionProps> = ({ bgColor = 'bg-transparent', onOpenProduct }) => {
  const { config } = useConfig();
  const { searchTerm, setSearchTerm, categories, loading, filteredResults } = useProducts();

  const isEnabled = config?.features?.has_cart ?? true;
  if (!isEnabled) return null;

  if (loading) {
    return (
      <div className="flex flex-col items-center justify-center py-40 gap-4">
        <Loader2 className="animate-spin text-vete-primary" size={48} />
        <p className="text-vete-primary text-base font-bold italic animate-pulse">
          Cargando catálogo...
        </p>
      </div>
    );
  }

  return (
    <section id="ProductsSession" className={`relative w-full px-4 sm:px-6 md:px-8 lg:px-16 py-20 mt-10 ${bgColor}`}>
      <div className="mx-auto max-w-[1400px] w-full">
        
        {/* Cabecera y Buscador */}
        <div className="flex flex-col lg:flex-row lg:justify-between items-center gap-8 mb-16">
          <h2
            dangerouslySetInnerHTML={{
              __html: 'Lista de <span class="text-vete-primary">Productos</span>',
            }}
            className="text-vete-text-base text-4xl md:text-5xl font-black italic uppercase tracking-tighter"
          />
          <div className="relative w-full max-w-md group">
            <Search size={20} className="absolute left-4 top-1/2 -translate-y-1/2 text-vete-text-muted group-focus-within:text-vete-primary transition-colors" />
            <input
              type="text"
              placeholder="¿Qué estás buscando?"
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
              className="w-full pl-12 pr-4 py-4 bg-vete-surface border-2 border-vete-border-subtle text-vete-text-base shadow-xl placeholder:text-vete-text-muted text-sm font-medium rounded-2xl focus:outline-none focus:border-vete-primary transition-all"
            />
          </div>
        </div>

        {/* Resultados */}
        <div className="w-full">
          {searchTerm ? (
            <div className="animate-in fade-in slide-in-from-bottom-4 duration-300">
              <h3 className="mb-8 text-vete-primary text-2xl font-bold italic">
                Resultados para "{searchTerm}"
              </h3>
              <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-3 xl:grid-cols-4 justify-items-center gap-4 md:gap-5 lg:gap-6">
                {filteredResults?.map((p) => (
                  <ProductCard
                    key={p.prod_id}
                    producto={p}
                    onOpenDetail={(prod) => {
                      if (onOpenProduct) onOpenProduct(prod);
                    }}
                  />
                ))}
              </div>
            </div>
          ) : (
            <div className="flex flex-col gap-20">
              {categories.map((cat) => (
                <CategoryGroupCard
                  key={cat.cat_id}
                  title={cat.cat_nombre}
                  catId={cat.cat_id}
                  initialData={cat.productos}
                  onOpenDetail={(prod) => {
                    if (onOpenProduct) onOpenProduct(prod);
                  }}
                />
              ))}
            </div>
          )}
        </div>
      </div>
    </section>
  );
};

export default ProductsSession;