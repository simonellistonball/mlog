
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { useMetrics } from '@/hooks/useMetrics';
import { Plus, Settings, Archive } from 'lucide-react';
import { useNavigate } from 'react-router-dom';

export default function MetricsPage() {
  const { data: metrics = [], isLoading } = useMetrics();
  const navigate = useNavigate();

  const handleCreateMetric = () => {
    navigate('/metrics/create');
  };

  if (isLoading) {
    return (
      <div className="flex items-center justify-center min-h-[400px]">
        <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-primary"></div>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-3xl font-bold">Metrics</h1>
          <p className="text-muted-foreground">
            Manage your tracking metrics
          </p>
        </div>
        <Button onClick={handleCreateMetric}>
          <Plus className="w-4 h-4 mr-2" />
          New Metric
        </Button>
      </div>

      {/* Metrics Grid */}
      {metrics.length === 0 ? (
        <Card>
          <CardContent className="flex flex-col items-center justify-center py-12">
            <div className="text-6xl mb-4">📊</div>
            <h3 className="text-lg font-semibold mb-2">No metrics yet</h3>
            <p className="text-muted-foreground text-center mb-4">
              Create your first metric to start tracking data
            </p>
            <Button onClick={handleCreateMetric}>
              <Plus className="w-4 h-4 mr-2" />
              Create Metric
            </Button>
          </CardContent>
        </Card>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {metrics.map((metric) => (
            <Card key={metric.id} className="hover:shadow-md transition-shadow">
              <CardHeader className="pb-3">
                <div className="flex items-center justify-between">
                  <div className="flex items-center space-x-2">
                    <span className="text-2xl">{metric.icon || '📊'}</span>
                    <div>
                      <CardTitle className="text-lg">{metric.name}</CardTitle>
                      <CardDescription className="text-sm">
                        {metric.type} • {metric.category || 'General'}
                      </CardDescription>
                    </div>
                  </div>
                  <Button variant="ghost" size="sm">
                    <Settings className="w-4 h-4" />
                  </Button>
                </div>
              </CardHeader>
              <CardContent className="pt-0">
                {metric.description && (
                  <p className="text-sm text-muted-foreground mb-3">
                    {metric.description}
                  </p>
                )}
                <div className="flex items-center justify-between text-xs text-muted-foreground">
                  <span>
                    Created {new Date(metric.createdAt).toLocaleDateString()}
                  </span>
                  {metric.isArchived && (
                    <span className="flex items-center">
                      <Archive className="w-3 h-3 mr-1" />
                      Archived
                    </span>
                  )}
                </div>
              </CardContent>
            </Card>
          ))}
        </div>
      )}
    </div>
  );
}