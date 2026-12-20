/* =============================================================================
   ORQUESTADOR DE LANDING PAGE MULTI-TENANT (LandingPage)
   ============================================================================= */

import React, { useMemo, useState } from 'react';
import { useConfig } from '../../context/tenant_context';

/* --- Componentes de Infraestructura Visual --- */
import { SectionDivider } from '../../components/SectionDivider';
import { AmbientScrollAnimation } from '../../components/animations/AmbientScrollAnimation';
import { FloatingBottomBar } from '../../components/FloatingBottomBar';

/* --- Módulos Seccionales de la Landing --- */
import HeaderSession from './sessions/HederSession';
import HeroSession from './sessions/HeroSession';
import ProductsSession from './sessions/ProductsSession';
import ServicioSession from './sessions/ServicioSession';
import { PlanSession } from './sessions/PlanSession';
import PortfolioSession from './sessions/PortfolioSession';
import MapsSession from './sessions/MapsSession';
import FooterSession from './sessions/FooterSession';
import { PedidoDrawer } from '../pedido/PedidoDrawer';
import { ProductoDetallePage } from '../productodetalle/ProductoDetallePage';

export default function LandingPage(): React.JSX.Element {
  const { config } = useConfig();

  // Estados globales de apertura en la Landing Page
  const [isCartOpen, setIsCartOpen] = useState<boolean>(false);
  const [selectedProduct, setSelectedProduct] = useState<any | null>(null);

  // Evaluación de Feature Flags y Pipeline de Secciones...
  const hasHero = Boolean(config?.features?.has_hero);
  const hasProducts = Boolean(config?.features?.has_products);
  const hasServices = Boolean(config?.features?.has_services && config?.services_section?.items?.length);
  const hasPlans = Boolean(config?.features?.has_health_plans && config?.plans_section?.items?.length);
  const hasPortfolio = Boolean(config?.features?.has_portfolio && config?.portfolio_section?.items?.length);
  const hasMaps = Boolean(config?.features?.has_locations);
  const hasDividers = Boolean(config?.features?.has_dividers);
  const hasFloatingBottomBar = Boolean(config?.features?.has_floating_bottom_bar);

  const activeSectionsPipeline = useMemo(() => {
    const pipeline: any[] = [];
    if (hasHero) pipeline.push({ id: 'HeroSession', renderComponent: (bg: string) => <HeroSession bgColor={bg} /> });
    
    if (hasProducts) pipeline.push({ 
      id: 'ProductsSession', 

      renderComponent: (bg: string) => 
      <ProductsSession 
        bgColor={bg} 
        /* <!> 
        Error: Type '{ bgColor: string; onOpenProduct: (p: any) => void; }' is not assignable to type 'IntrinsicAttributes & ProductsSessionProps'.
  Property 'onOpenProduct' does not exist on type 'IntrinsicAttributes & ProductsSessionProps'.
        Error: Parameter 'p' implicitly has an 'any' type.
        */ 
        onOpenProduct={(p) => setSelectedProduct(p)} /> 
    });


    if (hasServices) pipeline.push({ id: 'ServicioSession', renderComponent: (bg: string) => <ServicioSession bgColor={bg} /> });
    if (hasPlans) pipeline.push({ id: 'PlanSession', renderComponent: (bg: string) => <PlanSession bgColor={bg} />, groupWithPrevious: hasServices });
    if (hasPortfolio) pipeline.push({ id: 'PortfolioSession', renderComponent: (bg: string) => <PortfolioSession bgColor={bg} /> });
    if (hasMaps) pipeline.push({ id: 'MapsSection', renderComponent: (bg: string) => <MapsSession bgColor={bg} /> });
    return pipeline;
  }, [hasHero, hasProducts, hasServices, hasPlans, hasPortfolio, hasMaps]);

  const renderedSections = useMemo(() => {
    let activeColor: 'secondary' | 'dark' = 'secondary';
    return activeSectionsPipeline.map((section, index) => {
      const isFirst = index === 0;
      if (!isFirst && !section.groupWithPrevious) {
        activeColor = activeColor === 'secondary' ? 'dark' : 'secondary';
      }
      return {
        ...section,
        currentTheme: activeColor,
        previousTheme: activeColor === 'secondary' ? 'dark' : 'secondary',
        isFirst,
      };
    });
  }, [activeSectionsPipeline]);

  return (
    <div className="relative overflow-x-hidden w-full min-h-screen m-0 p-0 bg-vete-dark text-vete-text-base font-sans">
      {config?.features?.has_background_animation && <AmbientScrollAnimation />}

      {/* Cabecera general */}
      <HeaderSession bgColor="bg-vete-secondary" />

      {/* Cuerpo principal */}
      <main className="relative w-full pt-24">
        {renderedSections.map((sec) => (
          <section key={sec.id} id={sec.id} className={`relative w-full ${sec.currentTheme === 'secondary' ? 'bg-vete-secondary' : 'bg-vete-dark'}`}>
            <div className="relative z-20">
              {sec.renderComponent('bg-transparent')}
            </div>
          </section>
        ))}
      </main>

      {/* MODAL DE DETALLE DE PRODUCTO */}
      {selectedProduct && (
        <ProductoDetallePage
          producto={selectedProduct}
          onClose={() => setSelectedProduct(null)}
          onOpenCart={() => {
            setSelectedProduct(null); // Cierra el modal de detalle
            setIsCartOpen(true);      // Abre el drawer del carrito
          }}
        />
      )}

      {/* DRAWER PRINCIPAL DEL CARRITO (Checkout) */}
      <PedidoDrawer
        isOpen={isCartOpen}
        onClose={() => setIsCartOpen(false)}
      />

      {hasFloatingBottomBar && <FloatingBottomBar />}
      <FooterSession bgColor="bg-vete-dark" />
    </div>
  );
}