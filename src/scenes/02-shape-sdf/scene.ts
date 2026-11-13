import type { ShaderScene } from '../../engine/types';
import fragment from './frag.glsl?raw';

const scene: ShaderScene = {
  id: '02-shape-sdf',
  title: 'SDF shapes',
  level: 2,
  blurb:
    'A 4x4 gallery, one panel per exercise: the distance field, anti-aliased masks, contours, boolean operators, smooth union, outline, glow and repetition, then per-cell identity, a drop shadow, and transforms (move, rotate, scale, and why their order matters).',
  fragment,
};

export default scene;
