/* =============================================================================
   CÓDIGO CORREGIDO Y LIMPIO: apps/web-client/src/pages/pedido/PedidoDrawer.tsx
   ============================================================================= */

import { useState } from 'react';
import { X, Package, Trash2, ShoppingCart } from 'lucide-react';
import { usePedidoStore } from '../../context/pedido_context';
import { useConfig } from '../../context/tenant_context';
import { PedidoItemRow } from './PedidoItemRow';
import { ConfirmationModal } from '../../components/ConfirmationModal';
import { PedidoFooterCollapsible } from './PedidoFooterCollapsible';

/**
 * Interfaz para las props del componente PedidoDrawer.
 * @interface PedidoDrawerProps
 * @property {boolean} isOpen - Controla la visibilidad del drawer.
 * @property {function(): void} onClose - Función para cerrar el drawer.
 */
interface PedidoDrawerProps {
  isOpen: boolean;
  onClose: () => void;
}
  
/**
 * Propiedades para el sub-componente `DrawerHeader`.
 * @interface DrawerHeaderProps
 * @property {number} itemCount - Cantidad total consolidada de productos en el pedido para el badge numérico.
 * @property {function(): void} onClose - Callback disparador para alternar el estado y cerrar la vista del drawer.
 */
interface DrawerHeaderProps {
  itemCount: number;
  onClose: () => void;
}

/**
 * Barra superior de navegación y marca para el Drawer de Pedidos (`DrawerHeader`).
 * 
 * Renderiza de forma completamente dinámica la identidad corporativa y los mensajes
 * configurados en el `config.json`, preparando el componente para futura internacionalización (i18n).
 *
 * @component
 * @param {DrawerHeaderProps} props - Propiedades de visualización y control de eventos.
 * @returns {JSX.Element} Encabezado estructurado con fondo decorativo y controles de acción.
 */
const DrawerHeader: React.FC<DrawerHeaderProps> = ({ itemCount, onClose }) => {
  const { config } = useConfig();
  
  const businessName = config?.business_name || 'Comercio';
  // Mensaje extraído a configuración para soportar futuras traducciones (i18n: es/pt)
  /* <!>
  Error: Property 'cart_header_subtitle' does not exist on type 'CustomMessagesConfig'. Did you mean 'cart_header_subtite'?
tenant_types.ts(398, 3): 'cart_header_subtite' is declared here.
  
  */
  const orderPrefixLabel = config?.custom_messages?.cart_header_subtitle || 'Su Pedido en';

  return (
    <div className={`
      /* --- Posición --- */
      relative                     /* Base para el fondo de pasto absoluto */
      flex                         /* Contenedor flexible */
      items-center                 /* Centrado vertical */
      justify-between              /* Separa identidad de botón cerrar */
      overflow-hidden              /* Corta el pasto que sobresalga */

      /* --- Dimensiones --- */
      p-5                          /* Padding interno generoso */
      min-h-[100px]                /* Altura mínima para lucir el diseño */

      /* --- Colores --- */
      bg-vete-secondary            /* Fondo secundario de la marca */
    `}>
      {/* --- FONDO DE PASTO INVERTIDO --- */}
      <img
        src="/tenant/nav.png"
        alt=""
        className={`
          /* --- Posición --- */
          absolute                     /* Flota detrás del contenido */
          top-0                        /* Pegado al techo del drawer */
          left-0                       /* Alineado al inicio */
          z-0                          /* Capa inferior */
          pointer-events-none          /* No interfiere con clics */

          /* --- Dimensiones --- */
          w-full h-full                /* Cubre todo el header */
          
          /* --- Estilo --- */
          object-cover                 /* No deforma la imagen */
          opacity-35                   /* Transparencia sutil para no tapar texto */
          
          /* --- Transformación --- */
          scale-y-[-1]                 /* EFECTO ESPEJO: Puntas hacia abajo */
        `}
      />

      {/* --- IDENTIDAD VISUAL DINÁMICA (Logo + Nombre Comercial) --- */}
      <div className="relative z-10 flex items-center gap-3">
        {/* Logo de la Empresa */}
        <img 
          src={config?.branding?.logo_url || '/tenant/logo.png'} 
          alt={`Logo ${businessName}`} 
          className="w-10 h-10 object-contain shrink-0" 
        />

        <div className={`
          relative z-10
          flex flex-col
          leading-tight
          text-vete-base
        `}>
          {/* Testo arriba Su Pedido <!> mejorar esta parte un recuado ao algo que no aumente el tamanio mucho pero que no se perda en el contrste no se ve mucho  */}
          <span className={`
            text-[9px]
            font-bold
            uppercase
            tracking-widest
            opacity-75
          `}>
            {orderPrefixLabel}
          </span>
          {/* Nombre de empresa  */}
          <span className={`
            text-lg
            font-black
            uppercase
            tracking-tight
          `}>
            {businessName}<span className="text-vete-primary">.</span>
          </span>
        </div>

      </div>

      {/* --- BOTÓN CERRAR --- */}
      <button 
        onClick={onClose} 
        className={`
          /* --- Posición --- */
          relative z-10
          flex items-center justify-center
          
          /* --- Dimensiones --- */
          w-10 h-10
          p-2

          /* --- Colores --- */
          bg-red-400
          text-vete-surface
          
          /* --- Estilo --- */
          rounded-full
          shadow-lg
          
          /* --- Animación --- */
          hover:bg-vete-primary
          active:scale-90
          transition-all
          duration-300
        `}
        aria-label="Cerrar carrito"
      >
        <X size={20} strokeWidth={3} />
      </button>
    </div>
  );
};

/**
 * Renderiza el contenido del drawer, mostrando la lista de productos.
 * @param {Object} props - Propiedades del componente.
 * @param {any[]} props.pedido - Array de ítems del pedido.
 * @returns {JSX.Element} Componente DrawerContent.
 */
const DrawerContent = ({ pedido }: { pedido: any[] }) => (
  <div className={`
    /* --- Posición --- */
    flex-1 overflow-y-auto
    /* --- Dimensiones --- */
    p-4
    /* --- Colores --- */
    bg-vete-dark
  `}>
    {pedido.length === 0 ? (
      <div className="flex flex-col items-center justify-center h-full text-vete-text-muted gap-4">
        <Package size={64} className="opacity-20" />
        <p className="font-bold italic">Tu carrito está vacío</p>
      </div>
    ) : (
      <div className="flex flex-col gap-3">
        {pedido.map((item) => (
          <PedidoItemRow key={item.producto.prod_id} item={item} />
        ))}
      </div>
    )}
  </div>
);

/**
 * Contenedor Maestro del Carrito de Compras (`PedidoDrawer`).
 * 
 * Componente orquestador que gestiona la visualización lateral (Drawer) del pedido.
 *
 * @component
 * @param {PedidoDrawerProps} props - Propiedades de control de visibilidad.
 * @returns {JSX.Element} Panel lateral deslizable (Off-canvas) con el flujo completo de compra.
 */
export const PedidoDrawer = ({ isOpen, onClose }: PedidoDrawerProps) => {
  const { pedido, itemCount, clearPedido } = usePedidoStore();
  const [isClearCartModalOpen, setIsClearCartModalOpen] = useState(false);

  return (
    <>
      <div 
        onClick={onClose} 
        className={`fixed inset-0 z-[150] bg-vete-overlay/60 backdrop-blur-sm transition-opacity ${isOpen ? 'opacity-100 visible' : 'opacity-0 invisible'}`} 
      />
      
      <aside className={`fixed top-0 right-0 z-[160] flex flex-col h-full w-full max-w-md bg-vete-surface shadow-2xl transition-transform duration-500 ${isOpen ? 'translate-x-0' : 'translate-x-full'}`}>
        
        {/* Menú superior de la interfaz */}
        <DrawerHeader itemCount={itemCount} onClose={onClose} />
        
        {/* Contenido del drawer: lista de productos */}
        <DrawerContent pedido={pedido} />

        {/* Footer con el componente colapsable */}
        <PedidoFooterCollapsible 
          onClearCart={() => setIsClearCartModalOpen(true)} 
        />

      </aside>

      {/* Modal Menú Eliminar Carrito */}
      <ConfirmationModal
        isOpen={isClearCartModalOpen}
        onClose={() => setIsClearCartModalOpen(false)}
        onConfirm={() => { clearPedido(); setIsClearCartModalOpen(false); }}
        title="Vaciar Carrito"
        message="¿Estás seguro de que deseas eliminar todos los productos del carrito?"
        confirmButtonText="Vaciar carrito"
        confirmButtonColor="red"
        icon={<Trash2 size={24} />} 
      />
    </>
  );
};

export default PedidoDrawer;