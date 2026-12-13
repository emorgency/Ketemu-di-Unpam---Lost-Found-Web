import { useEffect, useState } from 'react'
import { deleteLostReport, deleteFoundReport, listAllReports, writeAudit } from '../../lib/api'
import { useAuth } from '../../context/useAuth'
import StatusBadge from '../../components/StatusBadge'
import EmptyState from '../../components/EmptyState'
import BackButton from '../../components/BackButton'
import { logger } from '../../lib/logger'

export default function ManageReports() {
  const { profile } = useAuth()
  const [reports, setReports] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [deleting, setDeleting] = useState(new Set())

  async function load() {
    setLoading(true)
    setError('')
    try {
      const a = await listAllReports({ limit: 100 })
      const merged = [
        ...a.lost.map((r) => ({ ...r, kind: 'Hilang', code: r.report_code })),
        ...a.found.map((r) => ({ ...r, kind: 'Temu', code: r.report_code })),
      ].sort((a, b) => new Date(b.created_at) - new Date(a.created_at))
      setReports(merged)
    } catch (e) {
      setError(e.message || 'Gagal memuat laporan')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => { load() }, [])

  async function doDelete(kind, id) {
    if (!window.confirm('Yakin ingin menghapus laporan ini? Tindakan tidak dapat dibatalkan.')) return
    setDeleting((prev) => new Set([...prev, id]))
    try {
      if (kind === 'Hilang') {
        await deleteLostReport(profile.id, id)
      } else {
        await deleteFoundReport(profile.id, id)
      }
      await writeAudit(profile.id, 'REPORT', id, 'DELETE_REPORT_VIA_ADMIN', { kind }, { kind, id })
      load()
    } catch (e) {
      setError(e.message || 'Gagal menghapus laporan')
      logger.error('ManageReports', 'Gagal hapus laporan', { id, kind, message: e.message })
    } finally {
      setDeleting((prev) => {
        const next = new Set(prev)
        next.delete(id)
        return next
      })
    }
  }

  if (error) return <div className="rounded-lg bg-red-50 p-4 text-sm text-red-700">{error}</div>
  if (loading) return <p className="text-sm text-gray-500">Memuat laporan...</p>

  return (
    <div className="mx-auto max-w-6xl space-y-4">
      <BackButton to="/officer" />
      <h1 className="text-xl font-bold">Kelola Laporan (Admin)</h1>
      <p className="text-sm text-gray-500">Hapus laporan yang melanggar, aneh, atau berbahaya. Tindakan dicatat di audit trail.</p>
      {reports.length === 0 ? (
        <EmptyState title="Belum ada laporan" desc="Laporan yang dibuat pengguna akan muncul di sini." />
      ) : (
        <div className="overflow-auto rounded-xl border">
          <table className="w-full min-w-[720px] text-sm">
            <thead className="bg-gray-50 text-left text-xs text-gray-500">
              <tr>
                <th className="p-3">Kode</th>
                <th className="p-3">Jenis</th>
                <th className="p-3">Barang</th>
                <th className="p-3">Pelapor</th>
                <th className="p-3">Status</th>
                <th className="p-3">Waktu</th>
                <th className="p-3">Aksi</th>
              </tr>
            </thead>
            <tbody>
              {reports.map((r) => (
                <tr key={r.id} className="border-t">
                  <td className="p-3 font-mono text-xs">{r.code}</td>
                  <td className="p-3 text-xs">{r.kind}</td>
                  <td className="p-3">{r.items?.name}</td>
                  <td className="p-3 text-xs">********<br /><span className="text-gray-400">identitas termasking</span></td>
                  <td className="p-3"><StatusBadge status={r.items?.status || r.status} /></td>
                  <td className="p-3 text-xs">{new Date(r.created_at).toLocaleString('id-ID')}</td>
                  <td className="p-3">
                    <button
                      onClick={() => doDelete(r.kind, r.id)}
                      disabled={deleting.has(r.id)}
                      className="rounded bg-red-600 px-2 py-1 text-xs text-white disabled:opacity-50"
                    >
                      Hapus
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  )
}
