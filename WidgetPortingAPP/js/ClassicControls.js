// Aqua controls measured from Safari 5.0.5 on Mac OS X 10.6.8.
// Inline vector artwork keeps previews and offline exports self-contained.
(function () {
  function svg(width, height, body) {
    const source = `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}"
      viewBox="0 0 ${width} ${height}" preserveAspectRatio="none">${body}</svg>`;
    return `url("data:image/svg+xml,${encodeURIComponent(source)}")`;
  }

  function gradient(id, stops) {
    return `<linearGradient id="${id}" x2="0" y2="1">${stops.map(([offset, color, opacity = 1]) =>
      `<stop offset="${offset}%" stop-color="#${color}" stop-opacity="${opacity}"/>`).join('')}</linearGradient>`;
  }

  // The sharp transition at the lower edge of the reflection is intentional.
  const pearl = [[0,'ededed'],[12,'fcfcfc'],[43,'f1f1f1'],[46,'e8e8e8'],
    [72,'f4f4f4'],[93,'ffffff'],[100,'e3e3e3']];
  const blue = [[0,'e4f0fb'],[16,'c0ddf6'],[43,'94caf2'],[47,'5aafeb'],
    [70,'86cafc'],[96,'b9faff'],[100,'a5deee']];
  const pressed = [[0,'9eb9db'],[13,'9fc4e2'],[40,'70afde'],[43,'449dd8'],
    [85,'90cbf8'],[100,'96c9de']];
  // The lower rim is translucent black. A solid gray line looks similar
  // on white but shows up as a light outline on dark widget backgrounds.
  const rim = [[0,'626262'],[46,'999999'],[84,'737373'],[100,'000000',.53]];
  const blueRim = [[0,'321d99'],[42,'0057be'],[80,'7594ae'],[100,'000000',.53]];
  // Use the compact Dashboard bezel with Retina glass shading. A filled
  // outline lets the long arm taper independently of the check's heel.
  function checkbox(state, disabled = false) {
    const tinted = state !== 'empty' && !disabled;
    const edge = tinted ? '58658b' : '838383';
    const glass = tinted
      ? [[0,'f3ffff'],[6,'dbf0fe'],[11,'cfe6f9'],[48,'a6d3f8'],
         [50,'8fc8f6'],[64,'99d0fa'],[85,'beeafe'],[100,'dbfcff']]
      : [[0,'ffffff'],[21,'ffffff'],[48,'f4f4f4'],[50,'ececec'],
         [72,'ececec'],[100,'f4f4f4']];
    const mark = state === 'mixed'
      ? '<path d="M9 15h14v4H9z"/>'
      : '<path d="M8.2 11.6Q7.8 10.5 9 10.5H11.4Q12.3 10.5 12.9 11.4L16 16.3L26.9 1.8Q27.5 1 28.5 1H30L18 21.3Q17.6 22 16.9 22H15.4Q14.7 22 14.2 21.2Z"/>';
    return svg(32, 32, `
      <defs>
        ${gradient('glass', glass)}
        <linearGradient id="depth" x2=".5" spreadMethod="reflect">
          <stop offset="0%" stop-color="#fff" stop-opacity=".2"/>
          <stop offset="13%" stop-color="${tinted ? '#4595e4' : '#fff'}" stop-opacity="${tinted ? .19 : .18}"/>
          <stop offset="100%" stop-color="${tinted ? '#4595e4' : '#fff'}" stop-opacity="0"/>
        </linearGradient>
      </defs>
      <rect x="4" y="7" width="24" height="24" rx="3.5" opacity=".16"/>
      <rect x="4" y="5" width="24" height="24" rx="3.5" fill="#${edge}"/>
      <rect x="5.5" y="6.5" width="21" height="21" rx="2" fill="url(#glass)"/>
      <rect x="5.5" y="6.5" width="21" height="21" rx="2" fill="url(#depth)"/>
      ${state === 'empty' ? '' : `<g>
        <g transform="translate(0 1)" fill="#fff" opacity=".36">${mark}</g>
        <g fill="${disabled ? '#333' : '#102333'}">${mark}</g>
      </g>`}`);
  }

  function radioButton(selected, disabled = false) {
    const tinted = selected && !disabled;
    const shape = (inset, attrs) => `<circle cx="8" cy="7.5" r="${6.1 - inset}" ${attrs}/>`;
    const mark = '<circle cx="8" cy="7.5" r="1.95" fill="#24384a"/>';
    return svg(16, 16, `
      <defs>${gradient('face', tinted ? blue : pearl)}
        ${gradient('rim', tinted ? blueRim : rim)}
        <radialGradient id="shade">
          <stop offset="60%" stop-color="#0064bb" stop-opacity="0"/>
          <stop offset="100%" stop-color="#0064bb" stop-opacity=".22"/>
        </radialGradient>
      </defs>
      ${shape(0, 'fill="black" opacity=".15" transform="translate(0 1)" stroke="black" stroke-width=".5"')}
      ${shape(0, 'fill="url(#rim)"')}
      ${shape(1, 'fill="url(#face)"')}
      ${tinted ? shape(1, 'fill="url(#shade)"') : ''}
      ${selected ? mark : ''}`);
  }

  // Paint variable-width controls continuously. Slicing an SVG into caps
  // and a center strip leaves hairline seams in WebKit at fractional sizes.
  const button = 'linear-gradient(#eee, #fcfcfc 15%, #f0f0f0 43%, #e8e8e8 46%, #fff 92%, #e3e3e3)';
  const pressedButton = 'linear-gradient(#9eb9db, #9fc4e2 13%, #70afde 40%, #449dd8 43%, #90cbf8 85%, #96c9de)';
  const menuCap = svg(18, 18, `
    <defs>${gradient('blue', blue)}${gradient('edge', blueRim)}</defs>
    <path d="M0 0H14Q18 0 18 4V14Q18 18 14 18H0Z" fill="url(#edge)"/>
    <path d="M0 1H14Q17 1 17 4V14Q17 17 14 17H0Z" fill="url(#blue)"/>
    <path d="M6.1 7 8.5 3.2 10.9 7ZM6.1 11 8.5 14.8 10.9 11Z" fill="#091e30"/>`);

  function thumb(down, disabled) {
    const face = disabled ? pearl : down ? pressed : blue;
    const edge = disabled ? rim : [[0,'39249d'],[48,'0052b5'],[100,'617acc']];
    return svg(17, 17, `
      <defs>${gradient('face', face)}${gradient('edge', edge)}
        <radialGradient id="shade">
          <stop offset="55%" stop-color="#003496" stop-opacity="0"/>
          <stop offset="100%" stop-color="#003496" stop-opacity="${disabled ? 0 : down ? .46 : .24}"/>
        </radialGradient>
      </defs>
      <ellipse cx="8.5" cy="8.6" rx="6.1" ry="5.9" fill="black" opacity=".13" stroke="black" stroke-opacity=".5" stroke-width="1"/>
      <circle cx="8.5" cy="7.5" r="5" fill="url(#face)" stroke="url(#edge)"/>
      <circle cx="8.5" cy="7.5" r="4.5" fill="url(#shade)"/>
      <ellipse cx="8.5" cy="5.4" rx="3.3" ry="1.8" fill="white" opacity=".32"/>`);
  }

  const aqua = {
    box: checkbox('empty'), check: checkbox('checked'), mixed: checkbox('mixed'),
    radio: radioButton(false), dot: radioButton(true),
    disabledCheck: checkbox('checked', true), disabledMixed: checkbox('mixed', true),
    disabledDot: radioButton(true, true),
    thumb: thumb(false, false), drag: thumb(true, false), inactive: thumb(false, true)
  };

  const fields = 'input:not([type]), input[type=""], input:is([type=text], [type=password], [type=search], [type=email], [type=url], [type=tel])';
  const buttons = 'button, input:is([type=button], [type=submit], [type=reset])';
  const menus = 'select:not([multiple]):is(:not([size]), [size="0"], [size="1"])';
  const choices = 'input:is([type=checkbox], [type=radio])';
  const range = 'input[type=range]';
  const controls = [fields, buttons, menus, choices, range, 'textarea'].join(', ');
  // Snow Leopard counted the clear button inside the search field's size.
  // Generate common HTML sizes without changing the controls or their values.
  const searchWidths = Array.from({ length: 64 }, (_, i) =>
    `:where(input[type=search][size="${i + 1}"]) { width: calc(${((i + 1) * 0.61).toFixed(2)}em + 4px); }`
  ).join('\n');
  const style = document.createElement('style');
  // Keep the widget's own rules above these defaults, including simple
  // element selectors. Leave list boxes, file inputs and hidden fields alone.
  style.textContent = `
    @layer dashboard-controls {
      :where(${controls}) {
        -webkit-appearance: none;
        appearance: none;
        background: transparent;
        border: 0;
        padding: 0;
        color: black;
        font: 11px/normal "Lucida Grande", sans-serif;
        -webkit-font-smoothing: antialiased;
      }
      :where(${fields}, textarea) {
        background: white;
        border: 1px solid #999;
        padding: 2px;
        -webkit-user-select: text;
      }
      :where(${fields}) {
        box-sizing: border-box;
        height: calc(1em + 8px);
        border-color: #777 #bbb #ddd;
        box-shadow: inset 0 1px #0003, inset 0 1px 2px #0001;
        padding: 1px 1px 1px 3px;
        margin-top: 1px;
      }
      /* Reserve the space formerly occupied by the non-overlay scrollbar. */
      :where(textarea) {
        padding-inline-end: 17px;
        vertical-align: middle;
        border-top-color: #777;
      }
      :where(input[type=search]) {
        border-radius: 1em;
        height: 19px;
        padding: 1px 3px 1px 10.5px;
        border-color: #777 #bfbfbf #ddd;
        box-shadow: inset 0 1px 2px #0003;
      }
      :where(input[type=search]:not([size])) { width: calc(12em + 6px); }
      ${searchWidths}
      :where(input[type=search])::-webkit-search-cancel-button {
        -webkit-appearance: searchfield-cancel-button;
        opacity: .49;
      }
      :where(${fields}, textarea):disabled {
        color: #4c4c4c;
        border-color: #bbb #ddd #eee;
        box-shadow: none;
      }
      :where(textarea):disabled { border-color: #aaa; }
      /* WebKit reserves two fewer pixels for a disabled field's intrinsic width. */
      :where(${fields}):disabled:not([type=search]) { padding-right: 3px; }
      :where(${choices}) {
        width: 1.455em;
        height: 1.455em;
        margin: 2px 3px;
        margin-bottom: calc(2px + clamp(0px, 5.5px - .5em, 1px));
        vertical-align: middle;
        background: ${aqua.box} center / contain no-repeat;
      }
      :where(input[type=checkbox]):checked:not(:indeterminate) { background-image: ${aqua.check}; }
      :where(input[type=checkbox]):checked:disabled:not(:indeterminate) { background-image: ${aqua.disabledCheck}; }
      :where(input[type=checkbox]):indeterminate { background-image: ${aqua.mixed}; }
      :where(input[type=checkbox]):indeterminate:disabled { background-image: ${aqua.disabledMixed}; }
      :where(input[type=radio]) { background-image: ${aqua.radio}; }
      :where(input[type=radio]):checked { background-image: ${aqua.dot}; }
      :where(input[type=radio]):checked:disabled { background-image: ${aqua.disabledDot}; }
      :where(${buttons}, ${menus}) {
        box-sizing: border-box;
        height: 1.64em;
        /* Align the 15px mini control with the text baseline. */
        margin-bottom: clamp(0px, 5.5px - .5em, 1px);
        padding: 0 7px;
        border: 1px solid transparent;
        border-radius: 1em;
        box-shadow: 0 1px 1px rgba(0,0,0,.19), inset 0 1px 1px #fff5;
        background:
          linear-gradient(90deg, #0000000a, transparent 7px, transparent calc(100% - 7px), #0000000a) padding-box,
          ${button} padding-box, linear-gradient(#666, #999 48%, #0009) border-box;
      }
      :where(${buttons}):active:enabled {
        box-shadow: 0 1px 1px #0002;
        background: ${pressedButton} padding-box, linear-gradient(#321d99, #0057be 42%, #0009) border-box;
      }
      :where(${menus}) {
        /* The small menu cap shrinks, leaving more room before the label. */
        padding-left: max(7px, calc(18px - 1em));
        padding-right: min(22px, calc(11px + 1em));
        border-radius: 4px;
        box-shadow: 0 1px 1px #0002;
        background: ${menuCap} right center / 1.64em 100% no-repeat border-box,
          linear-gradient(#fff, #eee 43%, #dfdfdf 46%, #fbfbfb) padding-box,
          linear-gradient(#999, #999 85%, #0009) border-box;
      }
      :where(${choices}, ${menus}):active:enabled { filter: brightness(.82); }
      :where(${choices}, ${buttons}, ${menus}):disabled {
        filter: grayscale(1);
        opacity: .5;
      }
      :where(${range}) {
        width: 129px;
        height: 17px;
        margin-block: 1px 2px;
        vertical-align: middle;
      }
      :where(${range})::-webkit-slider-runnable-track {
        height: 5px;
        border-radius: 2px;
        background: linear-gradient(#0000009e 10%, #00000080 30%, #0000006c 50%, #0000004e 70%, #00000030 90%);
      }
      :where(${range})::-webkit-slider-thumb {
        -webkit-appearance: none;
        width: 17px;
        height: 17px;
        margin-top: -6px;
        background: ${aqua.thumb} center no-repeat;
      }
      :where(${range}):active::-webkit-slider-thumb { background-image: ${aqua.drag}; }
      :where(${range}):disabled::-webkit-slider-thumb { background-image: ${aqua.inactive}; }
      @media (forced-colors: none) {
        :where(${controls}):focus-visible {
          /* Overlapping half-pixel bands average to 80%, 53%, 27% at 1x. */
          outline: none;
          --dashboard-focus-ring:
            0 0 0 .5px rgba(63,152,221,.63),
            0 0 0 1px rgba(63,152,221,.36),
            0 0 0 1.5px rgba(63,152,221,.25),
            0 0 0 2px rgba(63,152,221,.19),
            0 0 0 2.5px rgba(63,152,221,.16),
            0 0 0 3px rgba(63,152,221,.20);
          box-shadow: var(--dashboard-focus-ring);
        }
        :where(${choices}):focus-visible {
          box-shadow: none;
          outline: 2px solid rgba(63,152,221,.8);
          outline-offset: -1px;
          border-radius: 4px;
        }
        :where(input[type=radio]):focus-visible { border-radius: 50%; }
        :where(${fields}, textarea):focus-visible {
          border-color: #5b8bb0 #7cacd1 #88b8dd;
          box-shadow: var(--dashboard-focus-ring), inset 0 0 0 1px #cce4f6,
            inset 0 2px 1px -1px #a0b8ca;
        }
        :where(${fields}, textarea):not([type=search]):focus-visible {
          border-radius: 1.5px;
        }
      }
    }
  `;
  (document.head || document.documentElement).prepend(style);
})();
