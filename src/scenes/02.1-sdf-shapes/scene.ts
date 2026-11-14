import type { ShaderScene } from '../../engine/types';
import fragment from './frag.glsl?raw';

const scene: ShaderScene = {
  id: '02.1-sdf-shapes',
  title: 'More SDF shapes',
  level: 2,
  blurb:
    'Starter — a 4x4 gallery of distance fields beyond the circle and the box: rounding, hollowing, segments and half-planes; mirror folds and polar shapes; exact shapes from Inigo Quilez read line by line; then a fake distance, an icon, a shape zoo and a morph tour.',
  fragment,
};

export default scene;
