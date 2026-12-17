import { useState } from 'react'
import { IconEye, IconEyeOff } from './Icons.jsx'

export default function Field({ label, type = 'text', value, onChange, error, hint, secret, className = '', ...rest }) {
  const [show, setShow] = useState(false)
  const t = secret ? (show ? 'text' : 'password') : type
  return (
    <label className={'field ' + className}>
      <span className="flabel">{label}</span>
      <span className="fwrap">
        <input type={t} value={value} onChange={(e) => onChange(e.target.value)} autoCapitalize="none" autoCorrect="off" spellCheck={false} {...rest} />
        {secret && (
          <button type="button" className="eye" aria-label={show ? 'Hide' : 'Show'} onClick={() => setShow(!show)}>
            {show ? <IconEyeOff /> : <IconEye />}
          </button>
        )}
      </span>
      {error ? <span className="ferr">{error}</span> : hint ? <span className="fhint">{hint}</span> : null}
    </label>
  )
}
