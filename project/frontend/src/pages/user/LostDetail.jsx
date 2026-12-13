import { useEffect, useState } from 'react'
import { useParams, Link } from 'react-router-dom'
import { supabase } from '../../lib/supabase'
import { listAuditLogs, withDbHint } from '../../lib/api'
import StatusBadge from '../../components/StatusBadge'
import StatusTimeline from '../../components/StatusTimeline'
import BackButton from '../../components/BackButton'

export default function LostDetail() {
  const { id } = useParams()
  const [report, setReport] = useState(null)
  const [logs, setLogs] = useState([])
  const [error, setError] = useState('')
  const [foundMatches, setFoundMatches] = useState([])
  const [matchesLoading, setMatchesLoading] = useState(false)

  useEffect(() => {
    setError('')
    supabase.from('lost_reports').select('*, items(*, categories(name))').eq('id', id).single()
      .then(({ data, error: qErr }) => {
        if (qErr) setError(withDbHint(qErr.message))
        else setReport(data)
      })
    listAuditLogs({ entityType: 'LOST_REPORT', entityId: id }).then(setLogs).catch(() => {})
  }, [id])

  // Cari barang ditemukan yang bisa diklaim (kategori sama, status siap klaim)
  useEffect(() => {
    if (!report?.items?.category_id) return
    setMatchesLoading(true)
    supabase.from('items')
      .select('*, found_reports(*), categories(name)')
      .eq('category_id', report.items.category_id)
      .in('status', ['DITEMUKAN', 'MENUNGGU_VERIFIKASI_PEMILIK'])
      .order('created_at', { ascending: false })
      .limit(20)
      .then(({ data, error: qErr }) => {
        if (qErr) setError(withDbHint(qErr.message))
        else setFoundMatches(data || [])
        setMatchesLoading(false)
      })
  }, [report?.items?.category_id])

  if (error) return <div className="rounded-lg bg-red-50 p-4 text-sm text-red-700">{error}</div>
  if (!report) return <p className="text-sm text-gray-500">Memuat...</p>

  return (
    <div className="mx-auto max-w-2xl space-y-4">
      <BackButton to="/laporan-saya" />
      <div className="flex items-center gap-2"><h1 className="text-xl font-bold">{report.report_code}</h1><StatusBadge status={report.status} /></div>
      <div className="rounded-xl border p-4 text-sm">
        <p><b>Barang:</b> {report.items?.name} ({report.items?.categories?.name})</p>
        <p><b>Lokasi hilang:</b> {report.lost_location}</p>
        <p><b>Waktu:</b> {new Date(report.lost_at).toLocaleString('id-ID')}</p>
        <p><b>Deskripsi:</b> {report.description}</p>
        {report.rejection_reason && <p className="mt-2 rounded bg-red-50 p-2 text-red-700"><b>Alasan penolakan:</b> {report.rejection_reason}</p>}
      </div>

      {/* Bagian barang ditemukan yang bisa diklaim */}
      <div className="space-y-2">
        <h2 className="mb-2 text-sm font-semibold">Barang Ditemukan yang Cocok</h2>
        <p className="text-xs text-gray-500">Jika barang di bawah adalah milik Anda, klik "Ajukan Klaim" dan petugas akan memverifikasi kepemilikan.</p>
        {matchesLoading ? <p className="text-sm text-gray-500">Memuat daftar barang ditemukan...</p>
          : foundMatches.length === 0 ? (
            <p className="text-sm text-gray-500">Belum ada barang ditemukan yang cocok. Petugas akan mencocokkan laporan Anda dengan barang ditemukan.</p>
          ) : (
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
              {foundMatches.map((item) => (
                <div key={item.id} className="rounded-xl border border-gray-200 bg-white p-3">
                  {item.image_url ? (
                    <img src={item.image_url} alt={item.name} className="w-full h-32 object-cover rounded-lg mb-2" />
                  ) : (
                    <div className="w-full h-32 rounded-lg border border-dashed bg-gray-50 flex items-center justify-center text-xs text-gray-400">Tidak ada foto</div>
                  )}
                  <div className="space-y-1">
                    <div className="flex items-center justify-between">
                      <h3 className="text-sm font-semibold text-gray-900">{item.name}</h3>
                      <span className="text-xs font-medium {item.status === 'DITEMUKAN' ? 'text-green-600 bg-green-50' : 'text-yellow-600 bg-yellow-50'} rounded px-2 py-0.5">
                        {item.status === 'DITEMUKAN' ? 'Ditemukan Barang' : 'Siap Klaim'}
                      </span>
                    </div>
                    <p className="text-xs text-gray-500">{item.categories?.name}{item.color ? ` • ${item.color}` : ''}</p>
                    <p className="text-xs text-gray-500">Lokasi ditemukan: {item.found_reports?.[0]?.found_location || '-'}</p>
                    <Link to={`/klaim/${item.id}`} className="w-full rounded-lg bg-blue-600 px-3 py-1.5 text-xs text-white text-center hover:bg-blue-700">
                      Ajukan Klaim
                    </Link>
                  </div>
                </div>
              ))}
            </div>
          )}
      </div>

      <div><h2 className="mb-2 text-sm font-semibold">Timeline penanganan</h2>
        <StatusTimeline events={logs.map((l) => ({ at: l.created_at, title: l.action, desc: JSON.stringify(l.new_value || {}).slice(0, 140), actor: l.actor?.nama }))} />
      </div>
      <Link to="/laporan-saya" className="inline-block rounded-lg border px-4 py-2 text-sm">Kembali</Link>
    </div>
  )
}
