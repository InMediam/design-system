import * as React from 'react'

const HEIGHT_TRANSITION = 'height 300ms cubic-bezier(0.25, 0.1, 0.25, 1)'

/**
 * Anima a altura `auto` do elemento quando o conteúdo muda de tamanho.
 * Devolve um callback ref; o elemento continua sem wrapper e com as classes
 * de layout do consumidor (flex, overflow, max-h).
 */
export function useAnimatedHeight<T extends HTMLElement>() {
  return React.useCallback((element: T | null) => {
    if (!element) return

    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)')
    let lastHeight = element.offsetHeight
    let isAnimating = false

    const release = () => {
      isAnimating = false
      element.style.removeProperty('height')
      element.style.removeProperty('transition')
      element.style.removeProperty('overflow')
      element.style.removeProperty('align-content')
    }

    const animate = (from: number, to: number) => {
      isAnimating = true
      // Durante a animação o conteúdo fica no tamanho natural: o overflow corta o
      // que excede a caixa e o align-content evita que o grid estique as linhas.
      if (getComputedStyle(element).overflowY === 'visible') {
        element.style.overflow = 'hidden'
      }
      element.style.alignContent = 'start'
      element.style.height = `${from}px`
      // Força o layout com a altura antiga para a transição ter um ponto de partida.
      element.getBoundingClientRect()
      element.style.transition = HEIGHT_TRANSITION
      element.style.height = `${to}px`
    }

    // O ResizeObserver roda depois do layout e antes da pintura, então a altura
    // nova nunca chega a aparecer antes de a animação começar.
    const observer = new ResizeObserver(() => {
      if (isAnimating) return

      const from = lastHeight
      const to = element.offsetHeight
      lastHeight = to

      const isClosing = element.dataset.state === 'closed'
      if (from === to || isClosing || reducedMotion.matches) return

      animate(from, to)
    })

    // Ao liberar a altura, o ResizeObserver compara o tamanho natural com o
    // alvo e anima de novo se o conteúdo mudou durante a transição.
    const handleTransitionEnd = (event: TransitionEvent) => {
      if (event.target === element && event.propertyName === 'height') release()
    }

    observer.observe(element)
    element.addEventListener('transitionend', handleTransitionEnd)
    element.addEventListener('transitioncancel', handleTransitionEnd)

    return () => {
      observer.disconnect()
      element.removeEventListener('transitionend', handleTransitionEnd)
      element.removeEventListener('transitioncancel', handleTransitionEnd)
      release()
    }
  }, [])
}
