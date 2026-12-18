export default function PayPick({ value, onChange }) {
  return (
    <div className="mk-bar">
      <span>Pay with:</span>
      {[['wallet', 'Wallet'], ['savings', 'Savings'], ['loan', 'Loan']].map(([id, label]) => (
        <button key={id} type="button" className={id === value ? 'on' : ''} onClick={() => onChange(id)}>{label}</button>
      ))}
    </div>
  )
}
